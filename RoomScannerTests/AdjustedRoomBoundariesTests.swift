import XCTest
@testable import RoomScanner
final class AdjustedRoomBoundariesTests:XCTestCase {
    func testOpenPlanWithoutDividerNeverSplitsFromFurnitureNames() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Living / Kitchen")
        let house = House(room:room)
        XCTAssertEqual(AdjustedRoomBoundaries.splitSupportedRooms(house),house)
        XCTAssertEqual(AdjustedRoomBoundaries.splitSupportedRooms(AdjustedRoomBoundaries.splitSupportedRooms(house)),house)
    }
}

extension AdjustedRoomBoundariesTests {
    func testWallDerivedContourFollowsSupportedCornerAndRetainsLockedEvidence() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let a = UUID(),b = UUID()
        room.floorPolygon = [.init(x:0.02,y:0.02),.init(x:3,y:0),.init(x:3,y:3),.init(x:0,y:3)]
        room.floorOutlineSource = .wallBoundary
        room.walls = [.init(id:a,segment:.init(start:.init(x:0.02,y:0),end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high),.init(id:b,segment:.init(start:.init(x:0,y:0.02),end:.init(x:0,y:3)),height:2.5,thickness:0.1,confidence:.high)]
        room.openings = []
        let house = House(room:room),proposal = PlanAdjustmentEngine.propose(house)
        XCTAssertEqual(proposal.adjusted.allRooms[0].floorPolygon[0],.zero)
        XCTAssertNotEqual(RoomMeasurements(plan:proposal.adjusted.allRooms[0]).floorArea,RoomMeasurements(plan:room).floorArea)
        XCTAssertEqual(PlanAdjustmentEngine.propose(proposal.adjusted).adjusted,proposal.adjusted)
        XCTAssertEqual(house.allRooms[0].floorPolygon[0],.init(x:0.02,y:0.02))
        XCTAssertEqual(PlanAdjustmentEngine.propose(house,lockedWalls:[a]).adjusted.allRooms[0].floorPolygon,room.floorPolygon)
        room.floorOutlineSource = .capturedSurface
        XCTAssertEqual(PlanAdjustmentEngine.propose(House(room:room)).adjusted.allRooms[0].floorPolygon,room.floorPolygon)
    }
}

extension AdjustedRoomBoundariesTests {
    func testTargetedJoinKeepsOriginalObservationsAndCanUndo() throws {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"A")
        a.floorPolygon = [.init(x:0,y:0),.init(x:2,y:0),.init(x:2,y:2),.init(x:0,y:2)]
        a.floorOutlineSource = .wallBoundary;a.walls = [];a.openings = [];a.objects = [];a.transform = .identity
        var b = a;b.id = UUID();b.name = "B";b.transform.translation.x = 2
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"Ground",stories:[.init(index:0,rooms:[a,b])]),sources:[])
        let joined = try AdjustedRoomBoundaries.joining(a.id,b.id,name:"Living / Kitchen",in:floor)
        XCTAssertEqual(joined.house.allRooms.count,3)
        let accepted = try XCTUnwrap(joined.architecturalHouse.allRooms.first)
        XCTAssertEqual(joined.architecturalHouse.allRooms.count,1)
        XCTAssertEqual(Polygon2D.area(accepted.floorPolygon),8,accuracy:1e-8)
        XCTAssertEqual(Set(accepted.joinedFromRoomIDs ?? []),Set([a.id,b.id]))
        XCTAssertEqual(AdjustedRoomBoundaries.undoJoin(accepted.id,in:joined).house,floor.house)
        b.transform.translation.x = 2.1
        var gap = floor;gap.house.stories[0].rooms[1] = b
        XCTAssertThrowsError(try AdjustedRoomBoundaries.joining(a.id,b.id,name:"Room",in:gap))
    }
}
