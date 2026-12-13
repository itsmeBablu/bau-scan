import Foundation

/// Capture coordinate frames are meaningful only within a known capture session.
/// Independent sources require explicit matched features before sharing a floor.
enum ProjectFloorAssembly {
    enum Failure:Error { case invalidFloor, duplicateRoom, duplicateSource, missingPlacement }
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
    /// Add a separately saved capture to a draft without rebuilding its review,
    /// measurement or architectural metadata from a fragile field whitelist.
    static func addingAlignedCapture(_ candidate:House,reference:ProjectReference,matches:[RoomFeatureAlignment.Match],to floor:ProjectLayoutRevision.Floor) throws -> ProjectLayoutRevision.Floor {
        guard !floor.sources.contains(where:{$0.kind == reference.kind && $0.itemID == reference.itemID}) else { throw Failure.duplicateSource }
        let fit = try RoomFeatureAlignment.solve(matches)
        let registration = RoomFeatureAlignment.Record(source:reference,roomIDs:candidate.allRooms.map(\.id),matches:matches,transform:fit.transform,maximumResidual:fit.maximumResidual)
        try registration.validate()
        let existing = Observation(reference:floor.sources.first ?? reference,house:floor.house,placement:nil,sharedCoordinateFrame:true)
        let incoming = Observation(reference:reference,house:candidate,placement:fit.transform,sharedCoordinateFrame:false)
        let assembled = try assemble(id:floor.id,name:floor.name,order:floor.order,elevation:floor.elevation,observations:[existing,incoming])
        var result = floor
        result.house = assembled.house
        result.sources = Array(Set(floor.sources+[reference])).sorted {$0.id < $1.id}
        result.roomRegistrations = (floor.roomRegistrations ?? []).filter {$0.source != reference}+[registration]
        // Existing joint corrections still describe the unchanged old sources.
        // Retain their scoped provenance: clearing it would revive historical
        // source residuals as independent wall-thickness evidence. The new
        // source has its own registration and is not added to old constraints.
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[result],unresolved:[]).validate()
        return result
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
