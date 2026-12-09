import Foundation

/// A unique closed observed wall loop may replace an unsupported derived
/// contour. Gaps, branches, multiple components and captured floor surfaces are
/// deliberately refused. No hull, right-angle snapping or missing wall is added.
enum ObservedRoomBoundary {
    static func rebuilding(_ room:FloorPlan,lockedWalls:Set<UUID>,junctionTolerance:Double = 0.001) -> FloorPlan? {
        guard room.floorOutlineSource == .wallBoundary,!PlanBoundaryReview.issues(room).isEmpty,
              (3...256).contains(room.walls.count),room.floorPolygon.count <= 1000,
              junctionTolerance.isFinite,(0.000001...0.005).contains(junctionTolerance),
              Set(room.walls.map(\.id)).count == room.walls.count,
              room.walls.allSatisfy({ !lockedWalls.contains($0.id) && $0.confidence >= .medium && $0.length >= 0.01 && [$0.start.x,$0.start.y,$0.end.x,$0.end.y].allSatisfy(\.isFinite) }) else { return nil }
        let walls = room.walls.sorted { $0.id.uuidString < $1.id.uuidString }
        guard let first = walls.first else { return nil }
        var polygon = [first.start],end = first.end,used:Set<UUID> = [first.id]
        while used.count < walls.count {
            let candidates = walls.filter { !used.contains($0.id) && min($0.start.distance(to:end),$0.end.distance(to:end)) <= junctionTolerance }
            guard candidates.count == 1,let next = candidates.first else { return nil }
            polygon.append(end)
            end = next.start.distance(to:end) <= junctionTolerance ? next.end : next.start
            used.insert(next.id)
            if end.distance(to:polygon[0]) <= junctionTolerance && used.count < walls.count { return nil }
        }
        guard end.distance(to:polygon[0]) <= junctionTolerance,
              Polygon2D.triangulation(polygon).complete,Polygon2D.area(polygon) > 0.01 else { return nil }
        if Polygon2D.signedArea(polygon)*Polygon2D.signedArea(room.floorPolygon) < 0 { polygon.reverse() }
        if let index = polygon.indices.min(by:{ polygon[$0].x == polygon[$1].x ? polygon[$0].y < polygon[$1].y : polygon[$0].x < polygon[$1].x }) {
            polygon = Array(polygon[index...])+Array(polygon[..<index])
        }
        var result = room;result.floorPolygon = polygon
        guard PlanBoundaryReview.issues(result).isEmpty else { return nil }
        return result
    }
}
