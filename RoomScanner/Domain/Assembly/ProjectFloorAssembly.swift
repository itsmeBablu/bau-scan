import Foundation

/// Capture coordinate frames are meaningful only within a known capture session.
/// Independent sources require explicit matched features before sharing a floor.
enum ProjectFloorAssembly {
    enum Failure:Error { case invalidFloor, duplicateRoom, missingPlacement }
    struct Observation {
        var reference:ProjectReference
        var house:House
        var placement:Transform2D?
        var sharedCoordinateFrame:Bool
    }
    static func assemble(id:UUID,name:String,order:Int,elevation:Double?,observations:[Observation]) throws -> ProjectLayoutRevision.Floor {
        guard !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              elevation?.isFinite ?? true else { throw Failure.invalidFloor }
        var rooms:[FloorPlan] = [],ids = Set<UUID>()
        for observation in observations {
            guard observation.sharedCoordinateFrame || observation.placement != nil || observations.count == 1 else { throw Failure.missingPlacement }
            for var room in observation.house.allRooms {
                guard ids.insert(room.id).inserted else { throw Failure.duplicateRoom }
                if let placement = observation.placement {
                    let original = room.transform
                    room.transform = Transform2D(translation:placement.apply(original.translation),rotation:placement.rotation+original.rotation)
                }
                room.story = order
                rooms.append(room)
            }
        }
        let house = House(id:id,name:name,stories:[Story(index:order,rooms:rooms,floorElevation:elevation)])
        return .init(id:id,name:name,order:order,elevation:elevation,house:house,sources:observations.map(\.reference))
    }
    /// A floor-specific adjustment cannot drop or revise the unshown storeys.
    static func replacingDisplayedStories(in original:House,with adjusted:House) -> House {
        guard adjusted.id == original.id else { return original }
        let indices = adjusted.stories.map(\.index)
        guard Set(indices).count == indices.count,Set(indices).isSubset(of:Set(original.stories.map(\.index))) else { return original }
        var result = original
        for i in result.stories.indices {
            if let replacement = adjusted.stories.first(where:{$0.index == result.stories[i].index}) { result.stories[i] = replacement }
        }
        return result
    }

}
