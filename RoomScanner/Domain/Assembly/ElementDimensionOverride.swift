import Foundation

/// Approved derived association. Raw evidence lives in the independent companion.
enum ElementDimensionOverride {
    enum Failure:Error { case invalid,stale,lockedConflict,unsupported,hostConflict }
    struct Target:Codable,Equatable,Hashable { var roomID:UUID;var elementID:UUID? }
    struct Record:Codable,Equatable,Identifiable {
        var id = UUID()
        var createdAt = Date()
        var observationID:UUID
        var snapshotID:UUID
        var roomID:UUID
        var elementID:UUID?
        var quantity:ElementMeasurement.Quantity
        var metres:Double
        var source:ElementMeasurement.Source
        var sourceMethod:String
        var sources:[ProjectReference]
        var targets:[Target]
        var targetSnapshots:[ElementReview.Snapshot]
        var originalEnvelope:ArchitecturalEnvelope? = nil
        var originalEnvelopeRegistration:EnvelopeRegistration.Record? = nil
        var locked = true
        var method = "userConfirmedTypedDimension"
        var accuracyMm:Double? = nil
        var deviceValidationPending = true
        func validate(in floor:ProjectLayoutRevision.Floor) throws {
            guard createdAt.timeIntervalSince1970.isFinite,metres.isFinite,metres < 100_000,
                  metres > 0 || (quantity == .sillHeight && metres == 0),
                  sourceMethod == source.method,method == "userConfirmedTypedDimension",accuracyMm == nil,deviceValidationPending,
                  (1...100).contains(targets.count),Set(targets).count == targets.count,Set(targets.map(\.roomID)).count == targets.count,
                  (quantity != .wallLength && quantity != .clearCeilingHeight) || targets.count == 1,
                  targets.contains(.init(roomID:roomID,elementID:elementID)),sources.count <= 200,Set(sources).count == sources.count,
                  quantity == .clearCeilingHeight ? targets.allSatisfy({$0.elementID == nil}) : targets.allSatisfy({$0.elementID != nil}) else { throw Failure.invalid }
            var retained = ElementReview.Document(projectID:UUID());retained.snapshots = targetSnapshots;try retained.validate()
            guard Set(targetSnapshots.map(\.room.id)) == Set(targets.map(\.roomID)),Set(targetSnapshots.map(\.room.id)).count == targetSnapshots.count,
                  targetSnapshots.allSatisfy({$0.floorID == floor.id}),
                  targets.allSatisfy({ target in targetSnapshots.contains { $0.room.id == target.roomID && (target.elementID == nil || ElementReview.elementCount(target.elementID!,in:$0.room) == 1) } }),
                  targetSnapshots.contains(where:{$0.id == snapshotID && $0.room.id == roomID}) else { throw Failure.invalid }
            if quantity == .clearCeilingHeight {
                guard let originalEnvelope,ElementDimensionOverride.flatLevels(originalEnvelope) != nil,
                      let originalEnvelopeRegistration,sources.contains(originalEnvelopeRegistration.source) else { throw Failure.invalid }
                try originalEnvelopeRegistration.validate()
            } else if originalEnvelope != nil || originalEnvelopeRegistration != nil { throw Failure.invalid }
            // Removed targets remain historical. Existing locked targets may not
            // silently acquire different dimensions through another editor.
            for target in targets {
                if locked,let room = floor.house.allRooms.first(where:{$0.id == target.roomID}) {
                    let exists = quantity == .clearCeilingHeight || (quantity == .wallLength ? room.walls.contains(where:{$0.id == target.elementID}) : room.openings.contains(where:{$0.id == target.elementID}))
                    if exists { guard let value = Self.value(target,quantity:quantity,in:floor),abs(value-metres) <= 1e-6 else { throw Failure.lockedConflict } }
                }
            }
        }
        func matches(_ document:ElementMeasurement.Document) -> Bool {
            guard let observation = document.observations.first(where:{$0.id == observationID}) else { return false }
            guard document.snapshots.first(where:{$0.id == snapshotID}) == targetSnapshots.first(where:{$0.id == snapshotID}) else { return false }
            guard observation.source != .tap || ElementDimensionOverride.alignedTapEvidence(observation,in:document) else { return false }
            return observation.snapshotID == snapshotID && observation.roomID == roomID && observation.elementID == elementID && observation.quantity == quantity && observation.metres == metres && observation.source == source && observation.method == sourceMethod && observation.sources == sources
        }
        func matchesCurrentGeometry(_ floor:ProjectLayoutRevision.Floor) -> Bool {
            targets.allSatisfy { target in Self.value(target,quantity:quantity,in:floor).map {abs($0-metres) <= 1e-6} ?? false }
        }
        static func value(_ target:Target,quantity:ElementMeasurement.Quantity,in floor:ProjectLayoutRevision.Floor) -> Double? {
            guard let room = floor.house.allRooms.first(where:{$0.id == target.roomID}) else { return nil }
            if quantity == .clearCeilingHeight {
                guard abs(room.ceilingHeight.upperBound-room.ceilingHeight.lowerBound) <= 1e-6,room.walls.allSatisfy({abs($0.height-room.ceilingHeight.lowerBound) <= 1e-6}),
                      let envelope = floor.envelope,let level = ElementDimensionOverride.flatLevels(envelope),abs(level.height-room.ceilingHeight.lowerBound) <= 1e-6 else { return nil }
                return room.ceilingHeight.lowerBound
            }
            if quantity == .wallLength { return room.walls.first(where:{$0.id == target.elementID})?.length }
            guard let opening = room.openings.first(where:{$0.id == target.elementID}) else { return nil }
            switch quantity { case .openingWidth:return opening.width;case .openingHeight:return opening.height;case .sillHeight:return opening.sillHeight;default:return nil }
        }
    }
    struct Proposal:Equatable {
        var original:ProjectLayoutRevision.Floor
        var adjusted:ProjectLayoutRevision.Floor
        var affected:Set<Target>
    }
    static func canApply(_ observation:ElementMeasurement.Observation,in document:ElementMeasurement.Document,to floor:ProjectLayoutRevision.Floor) -> Bool {
        ElementMeasurement.mapping(observation,in:document,to:floor) == .exactSavedID && (observation.source != .tap || alignedTapEvidence(observation,in:document))
    }
    private static func alignedTapEvidence(_ observation:ElementMeasurement.Observation,in document:ElementMeasurement.Document) -> Bool {
        guard observation.source == .tap,let snapshot = document.snapshots.first(where:{$0.id == observation.snapshotID}),
              let session = document.sessions.first(where:{$0.id == observation.sessionID}),session.alignment == .confirmedRigid,
              session.snapshotID == snapshot.id,(3...12).contains(session.matches.count),
              let pose = session.pose,pose.columns.count == 3,pose.columns[1].y >= cos(5 * Double.pi/180) else { return false }
        let anchors = TapMeasurementAlignment.anchors(snapshot.room)
        var matched = Set<Int>()
        for match in session.matches {
            let candidates = anchors.filter {$0.position.distance(to:match.architecture) <= 1e-5}
            guard candidates.count == 1,let anchor = candidates.first,matched.insert(anchor.id).inserted else { return false }
        }
        return matched.count == session.matches.count
    }
    static func propose(_ observation:ElementMeasurement.Observation,document:ElementMeasurement.Document,floor:ProjectLayoutRevision.Floor,replaceLocked:Bool = false,keepWallStart:Bool = true) throws -> Proposal {
        try document.validate()
        try ProjectLayoutRevision(projectID:document.projectID,revision:1,floors:[floor],unresolved:[]).validate()
        guard document.observations.contains(observation),canApply(observation,in:document,to:floor),
              let snapshotID = observation.snapshotID,let roomID = observation.roomID,
              let owner = floor.observationHouse.allRooms.first(where:{$0.id == roomID}),owner.joinedFromRoomIDs == nil else { throw Failure.stale }
        // An accepted architectural envelope has its own explicit corner editor;
        // do not leave roof/ceiling/window surfaces behind while editing a plan.
        guard (floor.envelope == nil || observation.quantity == .clearCeilingHeight),floor.observationHouse.allRooms.count <= 100,floor.observationHouse.allRooms.reduce(0,{$0+$1.openings.count}) <= 1000 else { throw Failure.unsupported }
        var targets = [Target(roomID:roomID,elementID:observation.elementID)]
        let quantity = observation.quantity,value = observation.metres
        if [.openingWidth,.openingHeight,.sillHeight].contains(quantity) {
            guard let opening = owner.openings.first(where:{$0.id == observation.elementID}),owner.wall(withID:opening.wallID) != nil else { throw Failure.unsupported }
            let graph = HouseWallGraph(house:floor.observationHouse)
            let hosts = Set(graph.openingHosts.first(where:{$0.roomID == roomID && $0.openingID == opening.id})?.wallIDs ?? [])
            guard !hosts.isEmpty else { throw Failure.unsupported }
            let center = owner.transform.apply(opening.center),angle = opening.angle+owner.transform.rotation
            for room in floor.observationHouse.allRooms where room.id != roomID {
                var matches:[Opening] = []
                for candidate in room.openings {
                    let other = Set(graph.openingHosts.first(where:{$0.roomID == room.id && $0.openingID == candidate.id})?.wallIDs ?? [])
                    let point = room.transform.apply(candidate.center),delta = point-center
                    guard !hosts.isDisjoint(with:other),point.distance(to:center) <= 0.5,
                          abs(cos(candidate.angle+room.transform.rotation-angle)) >= cos(3 * .pi/180),
                          abs(delta.x*cos(angle)+delta.y*sin(angle)) < min(opening.width,candidate.width)*0.5 else { continue }
                    guard candidate.kind == opening.kind,abs(delta.x*cos(angle)+delta.y*sin(angle)) <= 0.05,room.joinedFromRoomIDs == nil else { throw Failure.unsupported }
                    matches.append(candidate)
                }
                guard matches.count <= 1 else { throw Failure.unsupported }
                if let match = matches.first { targets.append(.init(roomID:room.id,elementID:match.id)) }
            }
        }
        let affected = Set(targets)
        let previous = floor.elementDimensionOverrides ?? []
        let competing = previous.filter {$0.quantity == quantity && !Set($0.targets).isDisjoint(with:affected)}
        for record in competing {
            guard Set(record.targets).isSubset(of:affected) else { throw Failure.unsupported }
            if record.locked,abs(record.metres-value) > 1e-8,!replaceLocked { throw Failure.lockedConflict }
        }
        var result = floor
        let revisedEnvelope = observation.quantity == .clearCeilingHeight ? try clearHeightEnvelope(floor,room:owner,height:value) : nil
        result.elementDimensionOverrides = previous.filter { record in !competing.contains(where:{$0.id == record.id}) }
        if quantity == .wallLength {
            guard let wallID = observation.elementID else { throw Failure.invalid }
            if let old = floor.fieldWallLengths?.first(where:{$0.wallID == wallID}),old.locked,abs(old.metres-value) > 1e-8,!replaceLocked { throw Failure.lockedConflict }
            let field = FieldWallLength(wallID:wallID,metres:value);try field.validate()
            result.fieldWallLengths = (result.fieldWallLengths ?? []).filter {$0.wallID != wallID}+[field]
            result = try FieldLengthCorrection.propose(result,wallID:wallID,keepStart:keepWallStart).adjusted
        } else {
            for si in result.house.stories.indices { for ri in result.house.stories[si].rooms.indices {
                var room = result.house.stories[si].rooms[ri]
                guard targets.contains(where:{$0.roomID == room.id}) else { continue }
                if quantity == .clearCeilingHeight {
                    guard (floor.architecturalFeatures ?? []).isEmpty,!room.walls.isEmpty,
                          room.ceilingHeight.upperBound-room.ceilingHeight.lowerBound <= 0.02,
                          room.walls.allSatisfy({abs($0.height-room.ceilingHeight.upperBound) <= 0.02}) else { throw Failure.unsupported }
                    room.ceilingHeight = value...value
                    for i in room.walls.indices { room.walls[i].height = value }
                } else {
                    for i in room.openings.indices where affected.contains(.init(roomID:room.id,elementID:room.openings[i].id)) {
                        switch quantity { case .openingWidth:room.openings[i].width = value;case .openingHeight:room.openings[i].height = value;case .sillHeight:room.openings[i].sillHeight = value;default:break }
                    }
                }
                try validateHosts(room)
                result.house.stories[si].rooms[ri] = room
            } }
        }
        let originals = floor.observationHouse.allRooms.filter { room in targets.contains(where:{$0.roomID == room.id}) }.map { room in
            document.snapshots.first(where:{$0.floorID == floor.id && $0.room == room}) ?? ElementReview.Snapshot(id:UUID(),floorID:floor.id,room:room)
        }
        if let revisedEnvelope { result.envelope = revisedEnvelope }
        var record = Record(observationID:observation.id,snapshotID:snapshotID,roomID:roomID,elementID:observation.elementID,quantity:quantity,metres:value,source:observation.source,sourceMethod:observation.method,sources:observation.sources,targets:targets,targetSnapshots:originals)
        if quantity == .clearCeilingHeight { record.originalEnvelope = floor.envelope;record.originalEnvelopeRegistration = floor.envelopeRegistration }
        result.elementDimensionOverrides = (result.elementDimensionOverrides ?? [])+[record]
        try ProjectLayoutRevision(projectID:document.projectID,revision:1,floors:[result],unresolved:[]).validate()
        return .init(original:floor,adjusted:result,affected:affected)
    }
    private static func flatLevels(_ envelope:ArchitecturalEnvelope) -> (floor:Double,ceiling:ArchitecturalEnvelope.Face,height:Double)? {
        guard !envelope.analyze().missingOrInferredBoundary,envelope.faces.allSatisfy({!$0.inferred && [.floor,.ceiling,.wall].contains($0.kind)}) else { return nil }
        let floors = envelope.faces.filter {$0.kind == .floor},ceilings = envelope.faces.filter {$0.kind == .ceiling}
        guard floors.count == 1,ceilings.count == 1,let bottom = floors[0].vertices.first?.y,let top = ceilings[0].vertices.first?.y,top > bottom,
              floors[0].vertices.allSatisfy({abs($0.y-bottom) <= 0.001}),ceilings[0].vertices.allSatisfy({abs($0.y-top) <= 0.001}) else { return nil }
        return (bottom,ceilings[0],top-bottom)
    }
    private static func clearHeightEnvelope(_ floor:ProjectLayoutRevision.Floor,room:FloorPlan,height:Double) throws -> ArchitecturalEnvelope {
        guard floor.observationHouse.allRooms.count == 1,(floor.architecturalFeatures ?? []).isEmpty,
              let envelope = floor.envelope,let registration = floor.envelopeRegistration,let levels = flatLevels(envelope),
              floor.sources.contains(registration.source),room.walls.allSatisfy({abs($0.height-levels.height) <= 0.03}) else { throw Failure.unsupported }
        try registration.validate()
        let floorFace = envelope.faces.first {$0.kind == .floor}!
        let observed = floorFace.vertices.map { Point2D(x:$0.x,y:-$0.z) },plan = room.floorPolygon.map(room.transform.apply)
        guard plan.count >= 3,Polygon2D.triangulation(plan).complete,abs(levels.floor) <= 0.03,
              boundariesCorrespond(observed,plan),boundariesCorrespond(plan,observed) else { throw Failure.unsupported }
        let vertices = levels.ceiling.vertices.map { TechnicalPoint3(x:$0.x,y:levels.floor+height,z:$0.z) }
        let result = try envelope.replacing(faceID:levels.ceiling.id,vertices:vertices,openings:floor.inclinedOpenings ?? [])
        guard !result.analyze().missingOrInferredBoundary else { throw Failure.hostConflict }
        return result
    }
    /// Exact interval coverage by host-edge capsules, rather than a corner or
    /// midpoint sample that can overlook a different concave floor boundary.
    private static func boundariesCorrespond(_ points:[Point2D],_ host:[Point2D]) -> Bool {
        guard (3...512).contains(points.count),(3...512).contains(host.count) else { return false }
        let tolerance = 0.03
        for i in points.indices {
            let a = points[i],d = points[(i+1)%points.count]-a,energy = d.x*d.x+d.y*d.y
            if energy < 1e-12 {
                guard host.indices.contains(where:{Segment2D(start:host[$0],end:host[($0+1)%host.count]).distance(to:a) <= tolerance}) else { return false };continue
            }
            var intervals:[(Double,Double)] = []
            for j in host.indices {
                let edge = Segment2D(start:host[j],end:host[(j+1)%host.count])
                guard edge.length > 1e-8 else { continue }
                let u = edge.direction,offset = a-edge.start
                var low = 0.0,high = 1.0
                for (p,v,minValue,maxValue) in [(offset.x*u.x+offset.y*u.y,d.x*u.x+d.y*u.y,0.0,edge.length),(offset.x*u.y-offset.y*u.x,d.x*u.y-d.y*u.x,-tolerance,tolerance)] {
                    if abs(v) < 1e-12 { if p < minValue || p > maxValue { high = -1;break } }
                    else { let t = (minValue-p)/v,q = (maxValue-p)/v;low = max(low,min(t,q));high = min(high,max(t,q)) }
                }
                if high >= low { intervals.append((low,high)) }
                for center in [edge.start,edge.end] {
                    let v = a-center,b = 2*(v.x*d.x+v.y*d.y),c = v.x*v.x+v.y*v.y-tolerance*tolerance,discriminant = b*b-4*energy*c
                    if discriminant >= 0 {
                        let radius = sqrt(discriminant),start = max(0,(-b-radius)/(2*energy)),end = min(1,(-b+radius)/(2*energy))
                        if end >= start { intervals.append((start,end)) }
                    }
                }
            }
            var cursor = 0.0
            for interval in intervals.sorted(by:{$0.0 < $1.0}) {
                if interval.0 > cursor+1e-9 { return false };cursor = max(cursor,interval.1)
            }
            if cursor < 1-1e-9 { return false }
        }
        return true
    }
    private static func validateHosts(_ room:FloorPlan) throws {
        for opening in room.openings {
            guard let host = room.wall(withID:opening.wallID),opening.sillHeight >= 0,opening.height > 0,opening.width > 0,
                  opening.sillHeight+opening.height <= host.height+0.01 else { throw Failure.hostConflict }
            let direction = host.segment.direction
            for point in [opening.segment.start,opening.segment.end] {
                let delta = point-host.start,along = delta.x*direction.x+delta.y*direction.y
                guard along >= -0.001,along <= host.length+0.001,abs(delta.x*direction.y-delta.y*direction.x) <= host.thickness/2+0.01 else { throw Failure.hostConflict }
            }
            for other in room.openings where other.id != opening.id && other.wallID == opening.wallID {
                let a = opening.segment.start-host.start,b = opening.segment.end-host.start,c = other.segment.start-host.start,d = other.segment.end-host.start
                let x = [a,b].map {$0.x*direction.x+$0.y*direction.y},y = [c,d].map {$0.x*direction.x+$0.y*direction.y}
                if min(x.max()!,y.max()!)-max(x.min()!,y.min()!) > 0.001 && min(opening.sillHeight+opening.height,other.sillHeight+other.height)-max(opening.sillHeight,other.sillHeight) > 0.001 { throw Failure.hostConflict }
            }
        }
    }
    static func validateEvidence(_ revision:ProjectLayoutRevision,document:ElementMeasurement.Document) throws {
        try document.validate()
        guard document.projectID == revision.projectID else { throw Failure.invalid }
        for record in revision.floors.flatMap({$0.elementDimensionOverrides ?? []}) { guard record.matches(document) else { throw Failure.invalid } }
    }
}
