import Foundation

/// Explicit constrained correction, never automatic room scaling. Move one
/// corner along the measured wall; preserve all other locked wall lengths.
enum FieldLengthCorrection {
    enum Failure:Error { case ambiguousWall, unsupportedCorner, lockedNeighbour, invalidBoundary, openingConflict }
    struct Proposal:Equatable {
        var original:ProjectLayoutRevision.Floor
        var adjusted:ProjectLayoutRevision.Floor
        var movedWallIDs:Set<UUID>
    }
    static func propose(_ floor:ProjectLayoutRevision.Floor,wallID:UUID,keepStart:Bool = true) throws -> Proposal {
        guard floor.envelope == nil,(floor.architecturalFeatures ?? []).isEmpty else { throw Failure.unsupportedCorner }
        guard let field = floor.fieldWallLengths?.first(where:{$0.wallID == wallID}) else { throw Failure.ambiguousWall }
        try field.validate()
        let matches = floor.house.allRooms.filter { $0.walls.contains(where:{$0.id == wallID}) }
        guard matches.count == 1,let room = matches.first,room.joinedFromRoomIDs == nil,
              room.floorOutlineSource != .boundsEstimate,let wall = room.walls.first(where:{$0.id == wallID}) else { throw Failure.ambiguousWall }
        let old = keepStart ? wall.end : wall.start
        let target = keepStart ? wall.start+wall.segment.direction*field.metres : wall.end-wall.segment.direction*field.metres
        var adjustedRoom = room,moved = Set<UUID>()
        let neighbours = room.walls.filter { $0.id != wallID && ($0.start.distance(to:old) <= 0.001 || $0.end.distance(to:old) <= 0.001) }
        // A branch or a gap cannot be resolved by guessing a room boundary.
        guard neighbours.count == 1,room.floorPolygon.filter({ $0.distance(to:old) <= 0.001 }).count == 1 else { throw Failure.unsupportedCorner }
        let locked = LayoutMeasurementResolution.lockedWalls(floor).subtracting([wallID])
        guard neighbours.allSatisfy({ !locked.contains($0.id) }) else { throw Failure.lockedNeighbour }
        for i in adjustedRoom.walls.indices {
            let original = adjustedRoom.walls[i]
            if original.start.distance(to:old) <= 0.001 { adjustedRoom.walls[i].segment.start = target;moved.insert(original.id) }
            if original.end.distance(to:old) <= 0.001 { adjustedRoom.walls[i].segment.end = target;moved.insert(original.id) }
            guard adjustedRoom.walls[i].length >= 0.05 else { throw Failure.invalidBoundary }
        }
        adjustedRoom.floorPolygon = room.floorPolygon.map { $0.distance(to:old) <= 0.001 ? target : $0 }
        let polygon = adjustedRoom.floorPolygon
        guard Polygon2D.triangulation(polygon).complete,Polygon2D.area(polygon) > 0.1,
              Polygon2D.signedArea(polygon)*Polygon2D.signedArea(room.floorPolygon) > 0 else { throw Failure.invalidBoundary }
        for opening in room.openings {
            guard let host = opening.wallID,let changed = adjustedRoom.walls.first(where:{$0.id == host}) else { continue }
            guard changed.segment.distance(to:opening.segment.start) <= 0.01,
                  changed.segment.distance(to:opening.segment.end) <= 0.01 else { throw Failure.openingConflict }
        }
        var result = floor
        guard let si = result.house.stories.firstIndex(where:{ $0.rooms.contains(where:{$0.id == room.id}) }),
              let ri = result.house.stories[si].rooms.firstIndex(where:{$0.id == room.id}) else { throw Failure.ambiguousWall }
        result.house.stories[si].rooms[ri] = adjustedRoom
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[result],unresolved:[]).validate()
        return .init(original:floor,adjusted:result,movedWallIDs:moved)
    }
}
