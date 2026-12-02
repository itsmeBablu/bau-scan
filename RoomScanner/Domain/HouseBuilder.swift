import Foundation

/// Assembles a `House` from a `StructureInput`: each room passes through
/// `FloorPlanBuilder` (shared world coordinates ⇒ `transform = .identity`),
/// stories are inferred from floor elevation, rooms are named and
/// deduplicated. No RoomPlan dependency (v2, D26).
struct HouseBuilder {
    enum BuildError: Error, Equatable { case duplicateRoomID(UUID) }
    /// Shared world coordinates: no per-room alignment (house is aligned globally in v2).
    var planBuilder: FloorPlanBuilder = { var b = FloorPlanBuilder(); b.alignToLongestWall = false; return b }()
    var storyDetector = StoryDetector()
    var naming = RoomNaming()

    func build(from structure: StructureInput, name: String) throws -> House {
        var heights: [UUID:Double] = [:]
        for room in structure.rooms {
            guard heights[room.id] == nil else { throw BuildError.duplicateRoomID(room.id) }
            heights[room.id] = StoryDetector.floorHeight(of:room)
        }
        let storyOf = storyDetector.stories(floorHeights: heights)
        var names: [String] = []
        var plans: [FloorPlan] = []
        for scan in structure.rooms {
            let proposed = naming.proposedName(for: scan.sectionLabels, existingNames: names)
            var plan = planBuilder.build(from: scan, name: proposed)
            plan.story = storyOf[scan.id] ?? scan.story
            plan.transform = .identity
            let regions = RoomRegionBuilder.rooms(from:plan,scan:scan)
            for var region in regions {
                var labels = regions.count > 1 ? (scan.sections ?? []).filter {
                    Polygon2D.contains(region.floorPolygon,Point2D(projecting:$0.center))
                }.map(\.label) : scan.sectionLabels
                if regions.count > 1,!labels.contains(where:{ $0 != .unidentified }) {
                    labels = RoomNaming.suggestedLabels(objects:region.objects)
                    region.label = labels.first ?? .unidentified
                }
                region.name = naming.proposedName(for:labels,existingNames:names)
                names.append(region.name); plans.append(region)
            }
        }
        let indices = Set(plans.map(\.story)).sorted()
        let stories = indices.map { i in Story(index: i, rooms: plans.filter { $0.story == i }) }
        var house = House(id: structure.id, name: name, stories: stories)
        house.recoverStoryElevations(from: structure.rooms)
        return house
    }
    /// Preserve custom names/IDs only for the same physical region. Index-based
    /// IDs can refer to a different room after an older combined region splits.
    static func retainingRoomIdentity(_ rebuilt:House,from stored:House) -> House {
        var result = rebuilt
        var used = Set<UUID>()
        let reserved = Set(stored.allRooms.map(\.id))
        for si in result.stories.indices {
            for ri in result.stories[si].rooms.indices {
                var room = result.stories[si].rooms[ri]
                let area = Polygon2D.area(room.floorPolygon)
                let match = stored.allRooms.first { old in
                    guard !used.contains(old.id),old.story == room.story,
                          (old.sourceCaptureID ?? old.id) == (room.sourceCaptureID ?? room.id),
                          abs(Polygon2D.area(old.floorPolygon)-area) < 0.01 else { return false }
                    return abs(Polygon2D.intersectionArea([old.floorPolygon,room.floorPolygon])-area) < 0.01
                }
                if let match { room.id = match.id; room.name = match.name }
                else if reserved.contains(room.id) || used.contains(room.id) {
                    var bytes = room.id.uuid; bytes.0 ^= 0x52; bytes.1 ^= 0x47
                    var candidate = UUID(uuid:bytes)
                    while reserved.contains(candidate) || used.contains(candidate) {
                        bytes.15 &+= 1; candidate = UUID(uuid:bytes)
                    }
                    room.id = candidate
                }
                used.insert(room.id)
                result.stories[si].rooms[ri] = room
            }
        }
        return result
    }

}
