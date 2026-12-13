import Foundation
import PlanCleanup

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
                let inputs = room.walls.map { wall in
                    EndpointCleanup.Wall(id:wall.id,segment:wall.segment,isSupported:wall.confidence >= .medium,
                        isLocked:lockedWalls.contains(wall.id),openings:room.openings.filter { $0.wallID == wall.id }.map(\.segment))
                }
                let cleanup = EndpointCleanup.propose(inputs,settings:.init(maximumMovement:tolerance))
                for change in cleanup.changes {
                    guard let wi = room.walls.firstIndex(where:{$0.id == change.wallID}) else { continue }
                    result.stories[si].rooms[ri].walls[wi].segment = change.after
                    changes.append(.init(roomID:room.id,wallID:change.wallID,before:change.before,after:change.after,
                        explanation:"Wall endpoints joined at a supported intersection"))
                }
                result.stories[si].rooms[ri] = AdjustedRoomBoundaries.followingRepairs(original:room,adjusted:result.stories[si].rooms[ri],lockedWalls:lockedWalls,tolerance:tolerance)
                result.stories[si].rooms[ri] = OpeningHostRepair.repairing(result.stories[si].rooms[ri],original:room,tolerance:tolerance,lockedWalls:lockedWalls)
                if rebuildUnsupportedContours,let rebuilt = ObservedRoomBoundary.rebuilding(result.stories[si].rooms[ri],lockedWalls:lockedWalls) {
                    result.stories[si].rooms[ri] = rebuilt;boundaryRoomIDs.append(room.id)
                }
            }
        }
        return .init(original:house,adjusted:result,changes:changes,boundaryRoomIDs:boundaryRoomIDs)
    }
}
