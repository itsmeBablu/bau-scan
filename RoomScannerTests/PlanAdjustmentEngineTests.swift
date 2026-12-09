import XCTest
@testable import RoomScanner
final class PlanAdjustmentEngineTests:XCTestCase {
    func testSupportedCornerAndLockedWall() throws {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let a = UUID(),b = UUID()
        room.walls = [.init(id:a,segment:.init(start:.init(x:0.02,y:0),end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high),.init(id:b,segment:.init(start:.init(x:0,y:0),end:.init(x:0,y:3)),height:2.5,thickness:0.1,confidence:.high)]
        room.openings = []
        let original = House(room:room),proposal = PlanAdjustmentEngine.propose(original)
        XCTAssertEqual(proposal.adjusted.allRooms[0].walls[0].start,.zero)
        XCTAssertEqual(original.allRooms[0].walls[0].start.x,0.02)
        XCTAssertTrue(PlanAdjustmentEngine.propose(proposal.adjusted).changes.isEmpty)
        XCTAssertEqual(PlanAdjustmentEngine.propose(original,lockedWalls:[a]).adjusted.allRooms[0].walls[0],room.walls[0])
    }
}

extension PlanAdjustmentEngineTests {
    func testFieldLengthLockPreventsEndpointRepairAndReportsDiscrepancy() throws {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let wall = UUID()
        room.walls = [.init(id:wall,segment:.init(start:.init(x:0.02,y:0),end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high),.init(id:UUID(),segment:.init(start:.zero,end:.init(x:0,y:3)),height:2.5,thickness:0.1,confidence:.high)]
        room.openings = []
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[],fieldWallLengths:[.init(wallID:wall,metres:3.1)])
        let adjusted = LayoutMeasurementResolution.adjusting(floor)
        XCTAssertEqual(adjusted.house.allRooms[0].walls[0].segment,room.walls[0].segment)
        XCTAssertEqual(adjusted.fieldWallLengths,floor.fieldWallLengths)
        XCTAssertEqual(LayoutMeasurementResolution.lengthConflicts(floor).count,1)
        XCTAssertEqual(try XCTUnwrap(LayoutMeasurementResolution.lengthConflicts(floor).first).difference,0.12,accuracy:1e-8)
    }
}
