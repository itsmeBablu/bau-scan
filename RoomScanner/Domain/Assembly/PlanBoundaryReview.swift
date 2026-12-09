import Foundation

/// Screening of derived wall-boundary polygons, not physical accuracy. Captured
/// floor surfaces are independent evidence and are not invalidated by wall gaps.
enum PlanBoundaryReview {
    struct Issue:Identifiable,Equatable {
        var roomID:UUID
        var edgeIndex:Int
        var segment:Segment2D
        var nearestWallDistance:Double
        var id:String { roomID.uuidString+":"+String(edgeIndex) }
    }
    static func issues(_ room:FloorPlan) -> [Issue] {
        guard room.floorOutlineSource == .wallBoundary,room.floorPolygon.count <= 1000,room.walls.count <= 500 else { return [] }
        var result:[Issue] = []
        for i in room.floorPolygon.indices {
            let segment = Segment2D(start:room.floorPolygon[i],end:room.floorPolygon[(i+1)%room.floorPolygon.count])
            guard segment.length >= 0.1 else { continue }
            let distance = room.walls.map { $0.segment.distance(to:segment.midpoint) }.min() ?? .infinity
            // Same 26 cm support radius used by RoomRegionBuilder. This is a
            // legacy topology tolerance, not a sensor error/accuracy bound.
            if distance > 0.26 {
                result.append(.init(roomID:room.id,edgeIndex:i,segment:segment,nearestWallDistance:distance))
            }
        }
        return result
    }
    static func issues(_ house:House) -> [Issue] { house.allRooms.flatMap { issues($0) } }
}
