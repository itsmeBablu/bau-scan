import XCTest
@testable import RoomScanner

final class BeamRegionJoinTests:XCTestCase {
    func testOnlyConfirmedBeamCanProposeJoinAndOriginalRoomsRemainAvailable() throws {
        func room(_ x:Double,name:String) -> FloorPlan {
            var value = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:name)
            value.id = UUID();value.transform = .identity;value.openings = [];value.objects = []
            let p:[Point2D] = [.init(x:x,y:0),.init(x:x+2,y:0),.init(x:x+2,y:2),.init(x:x,y:2)]
            value.floorPolygon = p;value.floorOutlineSource = .wallBoundary
            value.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high) }
            return value
        }
        let a = room(0,name:"First"),b = room(2,name:"Second"),wc = room(5,name:"WC")
        let beam = ArchitecturalFeature(id:UUID(),kind:.overheadBeam,source:.manuallyConfirmed,footprint:[.init(x:1.9,y:0),.init(x:2.1,y:0),.init(x:2.1,y:2),.init(x:1.9,y:2)],bottomAboveFloor:2,topAboveFloor:2.5,sourceElementIDs:[a.walls[1].id,b.walls[3].id])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"House",stories:[.init(index:0,rooms:[a,b,wc])]),sources:[],architecturalFeatures:[beam])
        let joined = BeamRegionJoin.propose(floor)
        XCTAssertEqual(joined.observationHouse.allRooms.count,2)
        XCTAssertTrue(joined.observationHouse.allRooms.contains(where:{$0.id == wc.id}))
        XCTAssertTrue(joined.house.allRooms.contains(a));XCTAssertTrue(joined.house.allRooms.contains(b))
        XCTAssertEqual(joined,BeamRegionJoin.propose(joined))
        var unconfirmed = floor;unconfirmed.architecturalFeatures?[0].source = .observed
        XCTAssertEqual(BeamRegionJoin.propose(unconfirmed),unconfirmed)
    }
}
