import Foundation

/// Independent project companion. Review history is not a geometry override or
/// an accuracy certificate. Snapshot equality deliberately fails closed.
enum ElementReview {
    enum Failure:Error { case invalid,stale }
    enum Status:String,Codable,CaseIterable {
        case noted,needsMeasurement,reviewedByUser
        var title:String {
            switch self {
            case .noted:return "Noted"
            case .needsMeasurement:return "Needs measurement"
            case .reviewedByUser:return "Reviewed by user; accuracy not certified"
            }
        }
    }
    struct Snapshot:Codable,Equatable,Identifiable {
        var id:UUID
        var floorID:UUID
        var room:FloorPlan
    }
    struct Event:Codable,Equatable,Identifiable {
        var id:UUID = UUID()
        var createdAt:Date = Date()
        var snapshotID:UUID
        var roomID:UUID
        var elementID:UUID?
        var sourceCaptureID:UUID?
        var sources:[ProjectReference]
        var status:Status
        var note:String
        var noteIDs:[UUID] = []
        /// Raw/unmatched identifiers are evidence, not accepted associations.
        var unresolvedSourceIDs:[UUID] = []
        var method = "savedSnapshotExactID"
        var accuracyMm:Double? = nil
        var deviceValidationPending = true
    }
    struct Document:Codable,Equatable {
        var schemaVersion = 1
        var projectID:UUID
        var revision = 0
        var snapshots:[Snapshot] = []
        var events:[Event] = []
        func validate() throws {
            guard schemaVersion == 1,revision >= 0,revision < Int.max,snapshots.count <= 100,events.count <= 2000,
                  Set(snapshots.map(\.id)).count == snapshots.count,Set(events.map(\.id)).count == events.count else { throw Failure.invalid }
            for snapshot in snapshots {
                let room = snapshot.room
                func number(_ value:Double) -> Bool { value.isFinite && abs(value) < 100_000 }
                func point(_ value:Point2D) -> Bool { number(value.x) && number(value.y) }
                guard room.walls.count <= 500,room.openings.count <= 500,room.objects.count <= 1000,room.floorPolygon.count <= 256,
                      room.name.utf8.count <= 16_000,
                      point(room.transform.translation),room.transform.rotation.isFinite,
                      room.floorPolygon.allSatisfy(point),
                      number(room.ceilingHeight.lowerBound),number(room.ceilingHeight.upperBound),
                      room.floorSlabThickness.map(number) ?? true,
                      room.walls.allSatisfy({point($0.start) && point($0.end) && number($0.height) && number($0.thickness)}),
                      room.openings.allSatisfy({point($0.center) && number($0.width) && number($0.height) && number($0.sillHeight) && $0.angle.isFinite}),
                      room.objects.allSatisfy({point($0.center) && number($0.size.width) && number($0.size.depth) && number($0.height) && $0.angle.isFinite && $0.category.utf8.count <= 1000}),
                      Set(room.walls.map(\.id)+room.openings.map(\.id)+room.objects.map(\.id)).count == room.walls.count+room.openings.count+room.objects.count else { throw Failure.invalid }
            }
            for event in events {
                guard let snapshot = snapshots.first(where:{$0.id == event.snapshotID}),event.roomID == snapshot.room.id,
                      event.note.utf8.count <= 16_000,event.sources.count <= 200,event.noteIDs.count <= 100,event.unresolvedSourceIDs.count <= 100,
                      Set(event.noteIDs).count == event.noteIDs.count,Set(event.sources).count == event.sources.count,
                      Set(event.unresolvedSourceIDs).count == event.unresolvedSourceIDs.count,
                      event.accuracyMm == nil,event.deviceValidationPending,event.method == "savedSnapshotExactID",
                      event.createdAt.timeIntervalSince1970.isFinite,
                      event.sourceCaptureID == snapshot.room.sourceCaptureID,
                      event.elementID == nil || elementCount(event.elementID!,in:snapshot.room) == 1 else { throw Failure.invalid }
            }
        }
    }
    enum Mapping:Equatable { case exactSavedID,unresolved }
    static func elementCount(_ id:UUID,in room:FloorPlan) -> Int {
        room.walls.filter {$0.id == id}.count+room.openings.filter {$0.id == id}.count+room.objects.filter {$0.id == id}.count
    }
    static func mapping(_ event:Event,in document:Document,to floor:ProjectLayoutRevision.Floor) -> Mapping {
        // The store validates the whole document once. Do not revalidate every
        // event and snapshot for each visible history row.
        guard document.schemaVersion == 1,event.accuracyMm == nil,event.deviceValidationPending,
              event.method == "savedSnapshotExactID",document.snapshots.filter({$0.id == event.snapshotID}).count == 1,
              let snapshot = document.snapshots.first(where:{$0.id == event.snapshotID}),snapshot.floorID == floor.id,
              floor.observationHouse.allRooms.filter({$0.id == event.roomID}).count == 1,
              let current = floor.observationHouse.allRooms.first(where:{$0.id == event.roomID}),current == snapshot.room,
              event.sources == floor.sources,event.unresolvedSourceIDs.isEmpty,
              event.elementID == nil || elementCount(event.elementID!,in:current) == 1 else { return .unresolved }
        return .exactSavedID
    }
    static func appending(to document:Document,floor:ProjectLayoutRevision.Floor,roomID:UUID,elementID:UUID?,status:Status,note:String,noteIDs:[UUID] = []) throws -> Document {
        try document.validate()
        let matches = floor.observationHouse.allRooms.filter {$0.id == roomID}
        guard matches.count == 1,let room = matches.first,elementID == nil || elementCount(elementID!,in:room) == 1 else { throw Failure.invalid }
        var next = document
        let snapshot:Snapshot
        if let existing = next.snapshots.first(where:{$0.floorID == floor.id && $0.room == room}) { snapshot = existing }
        else { snapshot = .init(id:UUID(),floorID:floor.id,room:room);next.snapshots.append(snapshot) }
        next.events.append(.init(snapshotID:snapshot.id,roomID:roomID,elementID:elementID,sourceCaptureID:room.sourceCaptureID,sources:floor.sources,status:status,note:note,noteIDs:noteIDs))
        next.revision += 1
        try next.validate();return next
    }
}
