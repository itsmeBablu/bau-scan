import XCTest
@testable import RoomScanner

final class PlanBoundaryReviewTests:XCTestCase {
    func testMissingWallsFlagDerivedBoundaryWithoutChangingItsAreaOrSource() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.floorOutlineSource = .wallBoundary
        room.walls = [room.walls[0]]
        let original = room
        XCTAssertFalse(PlanBoundaryReview.issues(room).isEmpty)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        XCTAssertFalse(floor.areas.boundaryComplete)
        XCTAssertEqual(floor.areas.netFloorArea,Polygon2D.area(room.floorPolygon),accuracy:1e-8)
        XCTAssertEqual(room,original)
        room.floorOutlineSource = .capturedSurface
        XCTAssertTrue(PlanBoundaryReview.issues(room).isEmpty)
    }
    func testSuppliedExportsReplayWithoutMutatingTheirDecodedGeometry() throws {
        guard let directory = ProcessInfo.processInfo.environment["DWALK_PASCAL_EXPORTS"] else {
            throw XCTSkip("Set TEST_RUNNER_DWALK_PASCAL_EXPORTS to the extracted supplied-export directory. These private fixtures are not committed.")
        }
        let cases:[(String,Int,Int)] = [("UG",3,2),("EG_1",2,1),("1. OG _ flur",1,0),("2. OG _ Flur",2,0)]
        for (name,count,minimumIssues) in cases {
            let file = URL(fileURLWithPath:directory).appendingPathComponent(name).appendingPathComponent("house.json")
            let bytes = try Data(contentsOf:file)
            let house:House
            if let value = try? JSONDecoder().decode(House.self,from:bytes) { house = value }
            else { house = House(room:try JSONDecoder().decode(FloorPlan.self,from:bytes)) }
            let original = house
            XCTAssertEqual(house.allRooms.count,count,name)
            XCTAssertGreaterThanOrEqual(PlanBoundaryReview.issues(house).count,minimumIssues,name)
            let proposed = PlanAdjustmentEngine.propose(house)
            XCTAssertEqual(house,original,name)
            XCTAssertEqual(proposed.original,original,name)
            XCTAssertEqual(Set(proposed.adjusted.allRooms.map(\.id)),Set(original.allRooms.map(\.id)),name)
            for room in original.allRooms {
                let adjusted = try XCTUnwrap(proposed.adjusted.allRooms.first(where:{$0.id == room.id}))
                XCTAssertEqual(Set(adjusted.openings.map(\.id)),Set(room.openings.map(\.id)),name)
                XCTAssertEqual(adjusted.objects,room.objects,name)
            }
            XCTAssertEqual(try Data(contentsOf:file),bytes,name)
        }
    }
}
