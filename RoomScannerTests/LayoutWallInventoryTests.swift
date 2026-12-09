import XCTest
@testable import RoomScanner
final class LayoutWallInventoryTests:XCTestCase {
    func testSharedIdentityAppearsOnceButEqualGeometryRetainsIdentity() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First")
        var second = room;second.id = UUID()
        let shared = House(name:"Floor",stories:[.init(index:0,rooms:[room,second])])
        XCTAssertEqual(LayoutWallInventory.items(shared).count,room.walls.count)
        XCTAssertEqual(LayoutWallInventory.items(shared).first?.roomIDs.count,2)
        second.walls = second.walls.map { wall in var copy = wall;copy.id = UUID();return copy }
        XCTAssertEqual(LayoutWallInventory.items(House(name:"Floor",stories:[.init(index:0,rooms:[room,second])])).count,room.walls.count*2)
    }
}
