import XCTest
@testable import RoomScanner

final class OpeningHostRepairTests:XCTestCase {
    func testLockedOriginalCurrentAndCandidateHostsDoNotMoveOpening() {
        var source = room()
        let host = source.walls[0].id
        // An unhosted observation must not acquire a locked candidate host.
        XCTAssertEqual(OpeningHostRepair.repairing(source,original:source,lockedWalls:[host]),source)
        source.openings[0].wallID = host
        XCTAssertEqual(OpeningHostRepair.repairing(source,original:source,lockedWalls:[host]),source)
        var adjusted = source
        adjusted.openings[0].wallID = nil
        XCTAssertEqual(OpeningHostRepair.repairing(adjusted,original:source,lockedWalls:[host]),adjusted)
        let proposal = PlanAdjustmentEngine.propose(House(room:source),lockedWalls:[host])
        XCTAssertEqual(proposal.adjusted.allRooms[0].openings,source.openings)
        XCTAssertEqual(proposal.adjusted.allRooms[0].walls,source.walls)
        XCTAssertNotEqual(OpeningHostRepair.repairing(source,original:source).openings,source.openings)
    }
    private func room() -> FloorPlan {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.walls = [.init(id:UUID(),segment:.init(start:.zero,end:.init(x:3,y:0)),height:2.5,thickness:0.1,confidence:.high)]
        room.openings = [.init(id:UUID(),kind:.window,wallID:nil,center:.init(x:1,y:0.02),width:0.8,height:1,sillHeight:1,angle:0,confidence:.high)]
        return room
    }
    func testUniqueHostRepairPreservesDimensionsAndOriginalEvidence() {
        let original = room(),result = OpeningHostRepair.repairing(original,original:original)
        XCTAssertEqual(result.openings[0].wallID,original.walls[0].id)
        XCTAssertEqual(result.openings[0].center,.init(x:1,y:0))
        XCTAssertEqual(result.openings[0].width,original.openings[0].width)
        XCTAssertEqual(result.openings[0].sillHeight,1)
        XCTAssertNil(original.openings[0].wallID)
        XCTAssertEqual(result,OpeningHostRepair.repairing(result,original:original))
    }
    func testCompetingHostsAndShortWallRemainUnchanged() {
        var original = room()
        var other = original.walls[0];other.id = UUID();other.segment.start.y = 0.04;other.segment.end.y = 0.04
        original.walls.append(other)
        XCTAssertEqual(OpeningHostRepair.repairing(original,original:original),original)
        original.walls.removeLast();original.walls[0].segment.end.x = 0.5
        XCTAssertEqual(OpeningHostRepair.repairing(original,original:original),original)
    }
}
