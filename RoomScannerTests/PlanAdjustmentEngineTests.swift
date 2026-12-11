import XCTest
@testable import RoomScanner
final class PlanAdjustmentEngineTests:XCTestCase {
    func testConfiguredCleanupRepairsShortReturnWithoutLosingIDsOrObjects() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Short return")
        room.openings = []
        room.walls = [
            .init(id:UUID(),segment:.init(start:.init(x:0.02,y:0),end:.init(x:0.04,y:0)),height:2.5,thickness:0.1,confidence:.high),
            .init(id:UUID(),segment:.init(start:.zero,end:.init(x:0,y:1)),height:2.5,thickness:0.1,confidence:.high)
        ]
        let house = House(room:room)
        XCTAssertTrue(PlanAdjustmentEngine.propose(house,tolerance:0.01).changes.isEmpty)
        let proposal = PlanAdjustmentEngine.propose(house,tolerance:0.03)
        XCTAssertEqual(proposal.adjusted.allRooms[0].walls[0].start,.zero)
        XCTAssertEqual(proposal.adjusted.allRooms[0].walls.map(\.id),room.walls.map(\.id))
        XCTAssertEqual(proposal.adjusted.allRooms[0].objects,room.objects)
        XCTAssertTrue(PlanAdjustmentEngine.propose(proposal.adjusted,tolerance:0.03).changes.isEmpty)
    }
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


extension PlanAdjustmentEngineTests {
    func testNearCoincidentJunctionsDoNotDependOnWallEnumeration() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Observed junction")
        room.walls = [
            .init(id:UUID(),segment:.init(start:.init(x:0.02,y:0),end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high),
            .init(id:UUID(),segment:.init(start:.zero,end:.init(x:0,y:3)),height:2.5,thickness:0.1,confidence:.high),
            .init(id:UUID(),segment:.init(start:.init(x:0.0005,y:0),end:.init(x:1,y:2)),height:2.5,thickness:0.1,confidence:.high)
        ]
        room.openings = []
        let source = House(room:room),first = PlanAdjustmentEngine.propose(source)
        var reversed = source;reversed.stories[0].rooms[0].walls.reverse()
        let second = PlanAdjustmentEngine.propose(reversed)
        XCTAssertEqual(Dictionary(uniqueKeysWithValues:first.adjusted.allRooms[0].walls.map {($0.id,$0.segment)}),
                       Dictionary(uniqueKeysWithValues:second.adjusted.allRooms[0].walls.map {($0.id,$0.segment)}))
        XCTAssertEqual(PlanAdjustmentEngine.propose(first.adjusted).adjusted,first.adjusted)
        XCTAssertTrue(PlanAdjustmentEngine.propose(first.adjusted).changes.isEmpty)
        XCTAssertEqual(first.adjusted.allRooms[0].objects,room.objects)
        XCTAssertEqual(source.allRooms[0].walls,room.walls)
    }
    func testConflictingShortReturnIntersectionsAreWithheldAndNumericalNoiseIsNotARepair() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Short return")
        let horizontal = Wall(id:UUID(),segment:.init(start:.init(x:0.02,y:0),end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high)
        room.walls = [horizontal,
            .init(id:UUID(),segment:.init(start:.zero,end:.init(x:0,y:3)),height:2.5,thickness:0.1,confidence:.high),
            .init(id:UUID(),segment:.init(start:.init(x:0.02,y:0),end:.init(x:0.02,y:2)),height:2.5,thickness:0.1,confidence:.high)]
        room.openings = []
        XCTAssertEqual(PlanAdjustmentEngine.propose(House(room:room)).adjusted.allRooms[0].walls[0],horizontal)
        room.walls.removeLast();room.walls[0].segment.start = .init(x:1e-10,y:0)
        XCTAssertTrue(PlanAdjustmentEngine.propose(House(room:room)).changes.isEmpty)
    }
}
