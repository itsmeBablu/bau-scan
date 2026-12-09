import XCTest
@testable import RoomScanner

final class JointRoomPlacementTests:XCTestCase {
    private let points:[Point2D] = [.zero,.init(x:1,y:0),.init(x:0,y:1)]
    private var groups:[JointRoomPlacement.Group] {
        ["a","b","c"].map { .init(id:$0,roomIDs:[],house:House(name:$0,stories:[])) }
    }
    private func link(_ first:String,_ second:String,_ a:Point2D,_ b:Point2D) -> JointRoomPlacement.Constraint {
        .init(first:first,second:second,pairs:points.map { .init(first:$0+a,second:$0+b) })
    }
    func testJointLoopAlignsThreeSourcesWithoutScalingAndKeepsAnchorFixed() throws {
        let b = Point2D(x:10,y:2),c = Point2D(x:-5,y:7)
        let constraints = [link("a","b",.zero,b),link("b","c",b,c),link("a","c",.zero,c)]
        let result = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:"a")
        XCTAssertEqual(result.corrections["a"],.identity)
        XCTAssertLessThan(result.maximumResidual,0.000001)
        for point in points {
            XCTAssertLessThan(try XCTUnwrap(result.corrections["b"]).apply(point+b).distance(to:point),0.000001)
            XCTAssertLessThan(try XCTUnwrap(result.corrections["c"]).apply(point+c).distance(to:point),0.000001)
        }
        XCTAssertNil(result.accuracyMm)
        XCTAssertEqual(try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:"a"),result)
    }
    func testDisconnectedAndConflictingCyclesRequireReview() {
        XCTAssertThrowsError(try JointRoomPlacement.solve(groups:groups,constraints:[link("a","b",.zero,.zero)],anchor:"a"))
        let conflict = [link("a","b",.zero,.zero),link("b","c",.zero,.zero),link("a","c",.zero,.init(x:2,y:0))]
        XCTAssertThrowsError(try JointRoomPlacement.solve(groups:groups,constraints:conflict,anchor:"a"))
    }
    func testContinuousHouseRoomsCanCorrectPlacementWithoutChangingLocalDimensions() throws {
        var first = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First")
        var second = first;second.id = UUID();second.name = "Second"
        first.transform = .identity;second.transform = .init(translation:.init(x:10,y:2),rotation:0)
        let house = House(name:"House",stories:[.init(index:0,rooms:[first,second])])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[.init(kind:.house,itemID:house.id,library:"local")])
        let groups = try JointRoomPlacement.groups(floor)
        let a = "room:"+first.id.uuidString,b = "room:"+second.id.uuidString
        let constraint = link(a,b,.zero,second.transform.translation)
        let record = try JointRoomPlacement.solve(groups:groups,constraints:[constraint],anchor:a)
        let adjusted = try JointRoomPlacement.applying(record,to:floor)
        let corrected = try XCTUnwrap(adjusted.house.allRooms.first(where:{$0.id == second.id}))
        XCTAssertLessThan(corrected.transform.translation.length,0.000001)
        XCTAssertEqual(corrected.walls,second.walls)
        XCTAssertEqual(corrected.floorPolygon,second.floorPolygon)
        XCTAssertEqual(corrected.ceilingHeight,second.ceilingHeight)
        XCTAssertEqual(floor.house.allRooms[1].transform,second.transform)
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[adjusted],unresolved:[]).validate()
    }
}
