import Foundation

/// Unique, nearby architectural support only. No nearest-wall guess through
/// another room. Repaired endpoints and symbols stay on the same host plane.
enum OpeningHostRepair {
    static func repairing(_ adjusted:FloorPlan,original:FloorPlan,tolerance:Double = 0.05,lockedWalls:Set<UUID> = []) -> FloorPlan {
        guard tolerance.isFinite,(0.001...0.1).contains(tolerance),adjusted.walls.count <= 500 else { return adjusted }
        var result = adjusted
        for i in result.openings.indices {
            let opening = result.openings[i]
            let originalHost = original.openings.first(where:{$0.id == opening.id})?.wallID
            guard ![opening.wallID,originalHost].compactMap({$0}).contains(where:lockedWalls.contains) else { continue }
            // A valid observed host wins over competing nearby parallel faces.
            let candidates:[Wall]
            if let id = opening.wallID,let host = result.walls.first(where:{$0.id == id}),supports(host,opening:opening,tolerance:tolerance) { candidates = [host] }
            else { candidates = result.walls.filter { supports($0,opening:opening,tolerance:tolerance) } }
            guard candidates.count == 1,let host = candidates.first else { continue }
            guard !lockedWalls.contains(host.id) else { continue }
            let projected = host.segment.closestPoint(to:opening.center)
            var repaired = opening;repaired.wallID = host.id;repaired.center = projected
            // Choose the host direction closest to the original opening axis;
            // retaining its sign preserves door hinge/swing interpretation.
            let angle = host.segment.angle
            repaired.angle = cos(angle-opening.angle) >= 0 ? angle : angle + .pi
            guard host.segment.distance(to:repaired.segment.start) <= 0.001,
                  host.segment.distance(to:repaired.segment.end) <= 0.001 else { continue }
            result.openings[i] = repaired
        }
        return result
    }
    private static func supports(_ wall:Wall,opening:Opening,tolerance:Double) -> Bool {
        guard wall.confidence >= .medium,opening.confidence >= .medium,
              wall.length >= opening.width,abs(cos(wall.segment.angle-opening.angle)) >= cos(3 * .pi/180),
              wall.segment.distance(to:opening.center) <= tolerance else { return false }
        return wall.segment.distance(to:opening.segment.start) <= tolerance && wall.segment.distance(to:opening.segment.end) <= tolerance
    }
}
