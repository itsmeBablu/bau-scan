import Foundation

/// Accepted derived geometry. Capture packages are evidence, never edit targets.
struct ProjectLayoutRevision: Codable, Equatable {
    var schemaVersion = 1
    var projectID: UUID
    var revision: Int
    var floors: [Floor]
    var unresolved: [String]
    var stairLinks:[ProjectStairLink]? = nil
    struct Floor: Codable, Equatable, Identifiable {
        var id: UUID
        var name: String
        var order: Int
        /// Nil is an unknown building datum, not an assumed zero elevation.
        var elevation: Double?
        var house: House
        var sources: [ProjectReference]
        var architecturalFeatures:[ArchitecturalFeature]? = nil
        var wallMeasurements:[SharedWallMeasurement]? = nil
        var fieldWallLengths:[FieldWallLength]? = nil
        var envelope:ArchitecturalEnvelope? = nil
        var inclinedOpenings:[InclinedOpening]? = nil
        var observedRoofWindows:[ArchitecturalEnvelope.Face]? = nil
        var envelopeRegistration:EnvelopeRegistration.Record? = nil
        var roomRegistrations:[RoomFeatureAlignment.Record]? = nil
        var alternativeRoomIDs:[UUID]? = nil
        var jointPlacement:JointRoomPlacement.Record? = nil
        var openingResolutions:[SharedOpeningCorrection.Record]? = nil
        var floorSeparation:CaptureFloorSeparation.Evidence? = nil
        var fieldPlacementCorrections:[ThicknessPlacementProposal.Record]? = nil
    }
    func validate() throws {
        guard schemaVersion == 1, revision > 0, floors.count <= 200,
              Set(floors.map(\.id)).count == floors.count,
              floors.allSatisfy({ !$0.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && ($0.elevation?.isFinite ?? true) }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard Set((stairLinks ?? []).map(\.id)).count == (stairLinks ?? []).count else { throw CocoaError(.fileReadCorruptFile) }
        for link in stairLinks ?? [] { try link.validate(floors:floors) }
        func valid(_ point:Point2D) -> Bool { point.x.isFinite && point.y.isFinite && abs(point.x) < 100_000 && abs(point.y) < 100_000 }
        for floor in floors {
            let fieldPlacements = floor.fieldPlacementCorrections ?? []
            guard fieldPlacements.count <= 200,Set(fieldPlacements.map(\.id)).count == fieldPlacements.count else { throw CocoaError(.fileReadCorruptFile) }
            for record in fieldPlacements { try record.validate(in:floor) }
            if let separation = floor.floorSeparation {
                guard separation.accuracyMm == nil,separation.method == "observedHorizontalFloorPolygonsAndWallBottoms",
                      separation.unassignedElementIDs.count <= 12_000,
                      Set(separation.unassignedElementIDs).count == separation.unassignedElementIDs.count else { throw CocoaError(.fileReadCorruptFile) }
            }
            let openingIDs = Set(floor.house.allRooms.flatMap { $0.openings.map(\.id) })
            for resolution in floor.openingResolutions ?? [] {
                guard resolution.first != resolution.second,[resolution.first,resolution.second].contains(resolution.chosenObservation),
                      openingIDs.contains(resolution.first),openingIDs.contains(resolution.second),resolution.accuracyMm == nil,
                      resolution.method == "userConfirmedOpeningObservation" else { throw CocoaError(.fileReadCorruptFile) }
            }
            if let joint = floor.jointPlacement {
                guard joint.accuracyMm == nil,joint.maximumResidual.isFinite,(0...0.1).contains(joint.maximumResidual),
                      joint.source == "entered",joint.method == "confirmedFeatureMatchesJointRigidLeastSquares",
                      joint.corrections.count >= 2,joint.corrections.count <= 30,!joint.constraints.isEmpty,joint.constraints.count <= 200,
                      joint.corrections[joint.anchor] == .identity,
                      Set(joint.corrections.keys).isSubset(of:Set(floor.sources.map(\.id)+floor.house.allRooms.map { "room:"+$0.id.uuidString })),
                      joint.corrections.values.allSatisfy({ $0.translation.x.isFinite && $0.translation.y.isFinite && $0.rotation.isFinite }) else { throw CocoaError(.fileReadCorruptFile) }
                for constraint in joint.constraints {
                    guard constraint.first != constraint.second,joint.corrections[constraint.first] != nil,joint.corrections[constraint.second] != nil,
                          constraint.pairs.count >= 2,constraint.pairs.count <= 100,
                          constraint.pairs.allSatisfy({ valid($0.first) && valid($0.second) }) else { throw CocoaError(.fileReadCorruptFile) }
                }
            }
            try floor.envelopeRegistration?.validate()
            let alternatives = floor.alternativeRoomIDs ?? []
            guard Set(alternatives).count == alternatives.count,Set(alternatives).isSubset(of:Set(floor.house.allRooms.map(\.id))),
                  alternatives.count < floor.house.allRooms.count || alternatives.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            let registrations = floor.roomRegistrations ?? []
            guard registrations.count <= 2000,Set(registrations.map { $0.source.id }).count == registrations.count else { throw CocoaError(.fileReadCorruptFile) }
            for registration in registrations {
                try registration.validate()
                let retainedRoomIDs = Set(floor.house.allRooms.map(\.id)+floor.house.allRooms.compactMap(\.sourceCaptureID))
                guard floor.sources.contains(registration.source),Set(registration.roomIDs).isSubset(of:retainedRoomIDs) else { throw CocoaError(.fileReadCorruptFile) }
            }
            let features = floor.architecturalFeatures ?? []
            guard Set(features.map(\.id)).count == features.count else { throw CocoaError(.fileReadCorruptFile) }
            for feature in features {
                guard feature.footprint.allSatisfy(valid),
                      feature.bottomAboveFloor.map(\.isFinite) ?? true,
                      feature.topAboveFloor.map(\.isFinite) ?? true else { throw CocoaError(.fileReadCorruptFile) }
                if feature.kind == .stairOpening {
                    guard feature.footprint.count >= 3,Polygon2D.area(feature.footprint) > 1e-8,Polygon2D.triangulation(feature.footprint).complete else { throw CocoaError(.fileReadCorruptFile) }
                }
            }
            let fieldLengths = floor.fieldWallLengths ?? []
            guard Set(fieldLengths.map(\.wallID)).count == fieldLengths.count else { throw CocoaError(.fileReadCorruptFile) }
            let knownWalls = Set(floor.house.allRooms.flatMap { $0.walls.map(\.id) })
            for field in fieldLengths { try field.validate();guard knownWalls.contains(field.wallID) else { throw CocoaError(.fileReadCorruptFile) } }
            for measurement in floor.wallMeasurements ?? [] {
                guard !measurement.wallIDs.isEmpty,measurement.thickness.map({ $0.isFinite && $0 > 0 && $0 < 2 }) ?? true,
                      measurement.spread.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      !measurement.locked || measurement.thickness != nil else { throw CocoaError(.fileReadCorruptFile) }
            }
            guard (floor.observedRoofWindows?.count ?? 0) <= 1000,
                  floor.observedRoofWindows?.allSatisfy({ $0.kind == .window && ArchitecturalEnvelope.validPolygon($0) }) ?? true else { throw CocoaError(.fileReadCorruptFile) }
            if let envelope = floor.envelope {
                guard Set(envelope.faces.map(\.id)).count == envelope.faces.count,
                      envelope.faces.allSatisfy({ $0.vertices.count >= 3 && $0.vertices.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite } }) else { throw CocoaError(.fileReadCorruptFile) }
                for face in envelope.faces where face.originalVertices != nil {
                    guard ArchitecturalEnvelope.validPolygon(face),
                          face.originalVertices?.count == face.vertices.count,
                          face.originalVertices?.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy(\.isFinite)}) == true else { throw CocoaError(.fileReadCorruptFile) }
                }
                for opening in floor.inclinedOpenings ?? [] {
                    guard let host = envelope.faces.first(where:{ $0.id == opening.hostFaceID }) else { throw CocoaError(.fileReadCorruptFile) }
                    _ = try opening.measure(host:host)
                }
            } else if floor.inclinedOpenings?.isEmpty == false { throw CocoaError(.fileReadCorruptFile) }
            let rooms = floor.house.allRooms
            guard rooms.count <= 2000,Set(rooms.map(\.id)).count == rooms.count else { throw CocoaError(.fileReadCorruptFile) }
            for room in rooms {
                if let originals = room.joinedFromRoomIDs {
                    guard originals.count == 2,Set(originals).count == 2,!originals.contains(room.id),Set(originals).isSubset(of:Set(rooms.map(\.id))),Set(originals).isSubset(of:Set(alternatives)) else { throw CocoaError(.fileReadCorruptFile) }
                }
                guard valid(room.transform.translation),room.transform.rotation.isFinite,
                      room.floorPolygon.allSatisfy(valid),room.walls.count <= 10_000,
                      Set(room.walls.map(\.id)).count == room.walls.count,
                      Set(room.openings.map(\.id)).count == room.openings.count,
                      room.walls.allSatisfy({ valid($0.start) && valid($0.end) && $0.length > 0 && $0.height.isFinite && $0.height > 0 && $0.thickness.isFinite && $0.thickness > 0 }),
                      room.openings.allSatisfy({ opening in valid(opening.center) && opening.width.isFinite && opening.width > 0 && opening.height.isFinite && opening.height > 0 && opening.angle.isFinite && opening.sillHeight.isFinite && (opening.wallID == nil || room.walls.contains { $0.id == opening.wallID }) }) else { throw CocoaError(.fileReadCorruptFile) }
            }
        }
    }
}

/// The two faces must have independent registration before separation can be
/// interpreted as thickness. Preset-based alignment is deliberately excluded.
struct SharedWallMeasurement: Codable, Equatable {
    enum Source: String, Codable { case estimatedFromBothRooms, manuallyVerified, assumed, unknown }
    var roomIDs: [UUID]
    var wallIDs: [UUID]
    var thickness: Double?
    var spread: Double?
    var source: Source
    var locked: Bool
    static func estimate(roomIDs:[UUID],wallIDs:[UUID],separations:[Double],independentlyRegistered:Bool) -> Self {
        let values = separations.filter { $0.isFinite && $0 > 0 && $0 < 2 }.sorted()
        guard independentlyRegistered, Set(roomIDs).count >= 2, Set(wallIDs).count >= 2, values.count >= 3 else {
            return .init(roomIDs:roomIDs,wallIDs:wallIDs,source:.unknown,locked:false)
        }
        let median = values[values.count/2]
        let deviations = values.map { abs($0-median) }.sorted()
        let limit = max(0.01,3*deviations[deviations.count/2])
        let accepted = values.filter { abs($0-median) <= limit }
        let spread = (accepted.last ?? median)-(accepted.first ?? median)
        guard accepted.count >= 3, spread <= 0.05 else {
            return .init(roomIDs:roomIDs,wallIDs:wallIDs,source:.unknown,locked:false)
        }
        return .init(roomIDs:roomIDs,wallIDs:wallIDs,thickness:accepted[accepted.count/2],spread:spread,source:.estimatedFromBothRooms,locked:false)
    }
}
