import XCTest
@testable import RoomScanner

final class SharedOpeningCorrectionTests:XCTestCase {
    func testUserChoosesOneObservationWithoutAveragingOrMovingFinishedFaces() throws {
        func room(_ x:Double,_ right:Bool,_ width:Double) -> FloorPlan {
            var value = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:right ? "Right" : "Left")
            value.id = UUID();value.transform = .identity;value.objects = []
            let p:[Point2D] = [.init(x:x,y:0),.init(x:x+2,y:0),.init(x:x+2,y:2),.init(x:x,y:2)]
            value.floorPolygon = p;value.floorOutlineSource = .wallBoundary
            value.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high) }
            value.openings = [.init(id:UUID(),kind:.window,wallID:value.walls[right ? 3 : 1].id,center:.init(x:right ? x : x+2,y:1),width:width,height:1,sillHeight:0.9,angle:.pi/2,confidence:.high)]
            return value
        }
        let a = room(0,false,0.8),b = room(2.12,true,1)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"House",stories:[.init(index:0,rooms:[a,b])]),sources:[])
        XCTAssertEqual(SharedOpeningReview.issues(floor.house).count,1)
        let chosen = a.openings[0].id
        let proposal = try SharedOpeningCorrection.propose(floor,first:chosen,second:b.openings[0].id,chosen:chosen)
        let rooms = proposal.adjusted.house.allRooms
        XCTAssertEqual(rooms[0].openings[0].width,0.8);XCTAssertEqual(rooms[1].openings[0].width,0.8)
        XCTAssertEqual(rooms[0].walls,a.walls);XCTAssertEqual(rooms[1].walls,b.walls)
        XCTAssertEqual(rooms[0].openings[0].center.x,2,accuracy:1e-8)
        XCTAssertEqual(rooms[1].openings[0].center.x,2.12,accuracy:1e-8)
        XCTAssertEqual(floor.house.allRooms[1].openings[0].width,1)
        XCTAssertTrue(SharedOpeningReview.issues(proposal.adjusted.house).isEmpty)
        XCTAssertNil(proposal.adjusted.openingResolutions?.first?.accuracyMm)
    }
}
