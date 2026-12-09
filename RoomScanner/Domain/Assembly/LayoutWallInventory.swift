import Foundation

enum LayoutWallInventory {
    struct Item:Identifiable,Equatable {
        var id:UUID { wall.id }
        var wall:Wall
        var roomIDs:[UUID]
    }
    /// A shared observed wall may occur in multiple semantic room regions.
    /// Different walls with equal coordinates are never deduplicated here.
    static func items(_ house:House) -> [Item] {
        var result:[Item] = [],indices:[UUID:Int] = [:]
        for room in house.allRooms {
            for wall in room.walls {
                if let index = indices[wall.id] {
                    if !result[index].roomIDs.contains(room.id) { result[index].roomIDs.append(room.id) }
                } else {
                    indices[wall.id] = result.count
                    result.append(.init(wall:wall,roomIDs:[room.id]))
                }
            }
        }
        return result
    }
}
