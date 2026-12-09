import Foundation

/// Endpoint repairs are derived proposals. Locked dimensions exclude their walls.
/// No orthogonal snapping: supported angled intersections remain angled.
enum PlanAdjustmentEngine {
    struct Change:Codable,Equatable,Identifiable {
        var id:UUID { wallID }
        var roomID:UUID
        var wallID:UUID
        var before:Segment2D
        var after:Segment2D
        var explanation:String
    }
    struct Proposal:Equatable {
        var original:House
        var adjusted:House
        var changes:[Change]
        var boundaryRoomIDs:[UUID] = []
    }
    static func propose(_ house:House,lockedWalls:Set<UUID> = [],tolerance:Double = 0.05,rebuildUnsupportedContours:Bool = false) -> Proposal {
        var result = house,changes:[Change] = []
        var boundaryRoomIDs:[UUID] = []
        guard tolerance.isFinite,tolerance > 0,tolerance <= 0.1 else { return .init(original:house,adjusted:house,changes:[]) }
        for si in result.stories.indices {
            for ri in result.stories[si].rooms.indices {
                let room = house.stories[si].rooms[ri]
                for wi in room.walls.indices {
                    let wall = room.walls[wi]
                    guard !lockedWalls.contains(wall.id),wall.confidence >= .medium else { continue }
                    var segment = wall.segment
                    for endpoint in 0...1 {
                        let point = endpoint == 0 ? wall.start : wall.end
                        var candidates:[Point2D] = []
                        for other in room.walls where other.id != wall.id && other.confidence >= .medium {
                            let a = wall.segment.direction,b = other.segment.direction
                            let cross = a.x*b.y-a.y*b.x
                            guard abs(cross) > sin(10 * .pi/180) else { continue }
                            let delta = other.start-wall.start
                            let distance = (delta.x*b.y-delta.y*b.x)/cross
                            let intersection = wall.start+a*distance
                            if intersection.distance(to:point) <= tolerance && other.segment.distance(to:intersection) <= tolerance { candidates.append(intersection) }
                        }
                        // Conflicting junction hypotheses require targeted review.
                        guard let target = candidates.first,candidates.allSatisfy({ $0.distance(to:target) < 0.001 }) else { continue }
                        if endpoint == 0 { segment.start = target } else { segment.end = target }
                    }
                    guard segment.length >= 0.05,segment != wall.segment else { continue }
                    // A correction must not cut through a hosted opening.
                    let openings = room.openings.filter { $0.wallID == wall.id }
                    guard openings.allSatisfy({ segment.distance(to:$0.segment.start) <= 0.01 && segment.distance(to:$0.segment.end) <= 0.01 }) else { continue }
                    result.stories[si].rooms[ri].walls[wi].segment = segment
                    changes.append(.init(roomID:room.id,wallID:wall.id,before:wall.segment,after:segment,explanation:"Wall endpoints joined at a supported intersection"))
                }
                result.stories[si].rooms[ri] = AdjustedRoomBoundaries.followingRepairs(original:room,adjusted:result.stories[si].rooms[ri],lockedWalls:lockedWalls,tolerance:tolerance)
                result.stories[si].rooms[ri] = OpeningHostRepair.repairing(result.stories[si].rooms[ri],original:room,tolerance:tolerance)
                if rebuildUnsupportedContours,let rebuilt = ObservedRoomBoundary.rebuilding(result.stories[si].rooms[ri],lockedWalls:lockedWalls) {
                    result.stories[si].rooms[ri] = rebuilt;boundaryRoomIDs.append(room.id)
                }
            }
        }
        return .init(original:house,adjusted:result,changes:changes,boundaryRoomIDs:boundaryRoomIDs)
    }
}
