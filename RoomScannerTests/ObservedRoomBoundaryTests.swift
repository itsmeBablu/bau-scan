import XCTest
@testable import RoomScanner

final class ObservedRoomBoundaryTests:XCTestCase {
    private func room() -> FloorPlan {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let boundary:[Point2D] = [.zero,.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        room.walls = boundary.indices.map { .init(id:UUID(),segment:.init(start:boundary[$0],end:boundary[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high) }
        room.floorPolygon = [.zero,.init(x:5,y:0),.init(x:5,y:3),.init(x:0,y:3)]
        room.floorOutlineSource = .wallBoundary;room.transform = .identity;room.openings = [];room.objects = []
        return room
    }
    func testUniqueObservedLoopRepairsOnlyTheDerivedContourAndIsIdempotent() throws {
        let room = room(),original = room
        let repaired = try XCTUnwrap(ObservedRoomBoundary.rebuilding(room,lockedWalls:[]))
        XCTAssertEqual(Polygon2D.area(repaired.floorPolygon),12,accuracy:1e-10)
        XCTAssertTrue(PlanBoundaryReview.issues(repaired).isEmpty)
        XCTAssertEqual(repaired.walls,room.walls);XCTAssertEqual(repaired.openings,room.openings)
        XCTAssertEqual(repaired.id,room.id);XCTAssertEqual(repaired.name,room.name)
        XCTAssertEqual(room,original)
        let house = House(room:room)
        XCTAssertTrue(PlanAdjustmentEngine.propose(house).boundaryRoomIDs.isEmpty)
        let proposal = PlanAdjustmentEngine.propose(house,rebuildUnsupportedContours:true)
        XCTAssertEqual(proposal.boundaryRoomIDs,[room.id])
        let second = PlanAdjustmentEngine.propose(proposal.adjusted,rebuildUnsupportedContours:true)
        XCTAssertEqual(second.adjusted,proposal.adjusted)
        XCTAssertTrue(second.boundaryRoomIDs.isEmpty)
    }
    func testMissingWallsBranchesLockedDimensionsAndCapturedFloorsAreNotGuessed() {
        let original = room()
        var missing = original;missing.walls.removeLast()
        XCTAssertNil(ObservedRoomBoundary.rebuilding(missing,lockedWalls:[]))
        var branch = original
        branch.walls.append(.init(id:UUID(),segment:.init(start:.zero,end:.init(x:1,y:1)),height:2.5,thickness:0.1,confidence:.high))
        XCTAssertNil(ObservedRoomBoundary.rebuilding(branch,lockedWalls:[]))
        XCTAssertNil(ObservedRoomBoundary.rebuilding(original,lockedWalls:[original.walls[0].id]))
        var floor = original;floor.floorOutlineSource = .capturedSurface
        XCTAssertNil(ObservedRoomBoundary.rebuilding(floor,lockedWalls:[]))
    }
    func testRealAngledWallAndConcaveReturnSurviveWallOrderChanges() throws {
        var room = room()
        let boundary:[Point2D] = [.zero,.init(x:4,y:0),.init(x:4.5,y:2),.init(x:3,y:2),.init(x:3,y:3),.init(x:0,y:3)]
        room.walls = boundary.indices.map { .init(id:UUID(),segment:.init(start:boundary[$0],end:boundary[($0+1)%boundary.count]),height:2.5,thickness:0.1,confidence:.high) }
        room.floorPolygon = [.zero,.init(x:6,y:0),.init(x:6,y:3),.init(x:0,y:3)]
        let rebuilt = try XCTUnwrap(ObservedRoomBoundary.rebuilding(room,lockedWalls:[]))
        XCTAssertEqual(rebuilt.floorPolygon.count,6)
        XCTAssertEqual(Polygon2D.area(rebuilt.floorPolygon),Polygon2D.area(boundary),accuracy:1e-10)
        XCTAssertTrue(rebuilt.floorPolygon.contains(.init(x:4.5,y:2)))
        XCTAssertTrue(rebuilt.floorPolygon.contains(.init(x:3,y:2)))
        var reordered = room;reordered.walls.reverse()
        XCTAssertEqual(try XCTUnwrap(ObservedRoomBoundary.rebuilding(reordered,lockedWalls:[])).floorPolygon,rebuilt.floorPolygon)
        XCTAssertEqual(rebuilt.walls,room.walls)
    }
}
