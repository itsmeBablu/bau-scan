import XCTest
@testable import RoomScanner
final class RoomFeatureAlignmentTests:XCTestCase {
    func testDoorJambsAndCornerRecoverRigidPlacement() throws {
        let expected = Transform2D(translation:.init(x:4,y:3),rotation:0.7)
        let points:[Point2D] = [.init(x:0,y:0),.init(x:0.9,y:0),.init(x:2,y:3)]
        let result = try RoomFeatureAlignment.solve(points.map { .init(local:$0,floor:expected.apply($0)) })
        for p in points { XCTAssertLessThan(result.transform.apply(p).distance(to:expected.apply(p)),1e-10) }
        XCTAssertEqual(result.transform.apply(points[0]).distance(to:result.transform.apply(points[2])),points[0].distance(to:points[2]),accuracy:1e-10)
    }
    func testRejectsSingleFeatureCollapsedJambsAndScaling() {
        XCTAssertThrowsError(try RoomFeatureAlignment.solve([.init(local:.zero,floor:.zero)]))
        XCTAssertThrowsError(try RoomFeatureAlignment.solve([.init(local:.zero,floor:.zero),.init(local:.zero,floor:.zero)]))
        XCTAssertThrowsError(try RoomFeatureAlignment.solve([.init(local:.zero,floor:.zero),.init(local:.init(x:2,y:0),floor:.init(x:3,y:0))]))
    }
}

final class ProjectFloorAssemblyTests:XCTestCase {
    func testIndependentScansRequirePlacementAndDimensionsSurvive() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let ref = ProjectReference(kind:.room,itemID:room.id,library:"local")
        let first = ProjectFloorAssembly.Observation(reference:ref,house:House(room:room),placement:nil,sharedCoordinateFrame:false)
        XCTAssertThrowsError(try ProjectFloorAssembly.assemble(id:UUID(),name:"Floor",order:1,elevation:nil,observations:[first,first]))
        let placement = Transform2D(translation:.init(x:5,y:2),rotation:0.6)
        let moved = ProjectFloorAssembly.Observation(reference:ref,house:House(room:room),placement:placement,sharedCoordinateFrame:false)
        let floor = try ProjectFloorAssembly.assemble(id:UUID(),name:"First floor",order:1,elevation:3,observations:[moved])
        let actual = try XCTUnwrap(floor.house.allRooms.first)
        XCTAssertEqual(actual.walls,room.walls)
        XCTAssertEqual(actual.openings,room.openings)
        XCTAssertEqual(actual.floorPolygon,room.floorPolygon)
        XCTAssertEqual(actual.transform.translation,placement.apply(room.transform.translation))
        XCTAssertEqual(floor.house.stories.first?.floorElevation,3)
    }
}

extension RoomFeatureAlignmentTests {
    func testPreviewRotationPreservesCapturedLengthsAndIdentity() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let original = House(room:room)
        let rotated = RoomFeatureAlignment.rotatedPreview(original,radians:.pi/2)
        XCTAssertEqual(rotated.id,original.id)
        XCTAssertEqual(rotated.allRooms[0].walls,room.walls)
        XCTAssertEqual(rotated.allRooms[0].floorPolygon,room.floorPolygon)
        XCTAssertEqual(rotated.allRooms[0].transform.rotation,room.transform.rotation + .pi/2,accuracy:1e-8)
        XCTAssertEqual(RoomFeatureAlignment.rotatedPreview(original,radians:.nan),original)
    }
}

extension RoomFeatureAlignmentTests {
    func testDoorAndIndependentCornersProposeRigidPlacement() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let candidate = House(room:room)
        let expected = Transform2D(translation:.init(x:4,y:3),rotation:0.6)
        var target = candidate
        target.stories[0].rooms[0].transform = expected
        let proposals = RoomFeatureAlignment.proposals(candidate:candidate,floor:target)
        XCTAssertTrue(proposals.contains { $0.result.transform.translation.distance(to:expected.translation) < 1e-6 && abs($0.result.transform.rotation-expected.rotation) < 1e-6 })
        XCTAssertTrue(proposals.allSatisfy { $0.supportingCorners >= 1 })
        XCTAssertEqual(candidate.allRooms[0].walls,room.walls)
    }
    func testDoorwayWithoutIndependentCornerNeverProposesPlacement() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.walls = Array(room.walls.prefix(1))
        let house = House(room:room)
        XCTAssertTrue(RoomFeatureAlignment.proposals(candidate:house,floor:house).isEmpty)
    }
}

extension RoomFeatureAlignmentTests {
    func testRegistrationRecordRoundTripsAndRejectsChangedTransform() throws {
        let transform = Transform2D(translation:.init(x:2,y:3),rotation:0.4)
        let matches = [Point2D.zero,.init(x:1,y:0),.init(x:1,y:2)].map { RoomFeatureAlignment.Match(local:$0,floor:transform.apply($0)) }
        let solution = try RoomFeatureAlignment.solve(matches)
        var record = RoomFeatureAlignment.Record(source:.init(kind:.house,itemID:UUID(),library:"local"),roomIDs:[UUID()],matches:matches,transform:solution.transform,maximumResidual:solution.maximumResidual)
        XCTAssertNoThrow(try record.validate())
        XCTAssertEqual(try JSONDecoder().decode(RoomFeatureAlignment.Record.self,from:JSONEncoder().encode(record)),record)
        record.transform.translation.x += 0.1
        XCTAssertThrowsError(try record.validate())
    }
}

extension ProjectFloorAssemblyTests {
    func testDisplayedFloorAdjustmentPreservesOtherStoreys() {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Lower")
        a.story = 0
        var b = a;b.id = UUID();b.story = 1;b.name = "Upper"
        let original = House(name:"Home",stories:[.init(index:0,rooms:[a]),.init(index:1,rooms:[b])])
        var edited = House(id:original.id,name:original.name,stories:[original.stories[1]])
        edited.stories[0].rooms[0].name = "Adjusted upper"
        let result = ProjectFloorAssembly.replacingDisplayedStories(in:original,with:edited)
        XCTAssertEqual(result.stories[0],original.stories[0])
        XCTAssertEqual(result.stories[1].rooms[0].name,"Adjusted upper")
        XCTAssertEqual(result.stories.count,2)
        edited.id = UUID()
        XCTAssertEqual(ProjectFloorAssembly.replacingDisplayedStories(in:original,with:edited),original)
    }
}
