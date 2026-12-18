import XCTest
@testable import RoomScanner
final class RoomFeatureAlignmentTests:XCTestCase {
    func testDrawingPositionInversePreservesZoomedPannedCoordinates() throws {
        let bounds = Rect2D.bounding([.init(x:-2,y:-3),.init(x:8,y:5)]),size = Size2D(width:500,depth:300)
        let viewport = FeatureSelectionViewport(zoom:5,offset:.init(x:30,y:-40)),point = Point2D(x:1.75,y:0.6)
        let screen = viewport.screen(point,bounds:bounds,size:size)
        let restored = try XCTUnwrap(viewport.planPoint(at:screen,bounds:bounds,size:size))
        XCTAssertEqual(restored.x,point.x,accuracy:1e-10)
        XCTAssertEqual(restored.y,point.y,accuracy:1e-10)
        XCTAssertNil(viewport.planPoint(at:screen,bounds:bounds,size:.init(width:0,depth:300)))
        XCTAssertNil(FeatureSelectionViewport(zoom:.infinity).planPoint(at:screen,bounds:bounds,size:size))
    }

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


extension ProjectFloorAssemblyTests {
    func testSameCaptureIdentityCannotBeAddedAgainFromAnotherLibrary() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Existing")
        let source = ProjectReference(kind:.room,itemID:room.id,library:"local")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Floor",order:0,elevation:0,house:House(room:room),sources:[source])
        let incoming = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Cloud copy")
        let alias = ProjectReference(kind:.room,itemID:source.itemID,library:"cloud")
        let matches = [Point2D.zero,.init(x:1,y:0),.init(x:0,y:1)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
        XCTAssertThrowsError(try ProjectFloorAssembly.addingAlignedCapture(House(room:incoming),reference:alias,matches:matches,to:floor))
        XCTAssertEqual(floor.house.allRooms,[room])
        XCTAssertEqual(floor.sources,[source])
    }
}

extension RoomFeatureAlignmentTests {
    private func doorwayWithCorners(_ xs:[Double]) -> House {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Observed features")
        let host = Wall(id:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),height:2.5,thickness:0.1,confidence:.high)
        room.walls = [host]
        for x in xs {
            room.walls += [Wall(id:UUID(),segment:.init(start:.init(x:x,y:2),end:.init(x:x+1,y:2)),height:2.5,thickness:0.1,confidence:.high),
                           Wall(id:UUID(),segment:.init(start:.init(x:x,y:2),end:.init(x:x,y:3)),height:2.5,thickness:0.1,confidence:.high)]
        }
        room.openings = [.init(id:UUID(),kind:.door,wallID:host.id,center:.init(x:0.45,y:0),width:0.9,height:2,sillHeight:0,angle:0,confidence:.high)]
        return House(room:room)
    }
    func testTwoSourceCornersCompetingForOneTargetRequireReview() {
        let candidate = doorwayWithCorners([2,2.06]),floor = doorwayWithCorners([2.03])
        let found = RoomFeatureAlignment.discover(candidate:candidate,floor:floor)
        XCTAssertTrue(found.requiresCornerReview)
        XCTAssertTrue(found.proposals.isEmpty,"A target corner must not be assigned to whichever source corner is visited first")
        let reverse = RoomFeatureAlignment.discover(candidate:floor,floor:candidate)
        XCTAssertTrue(reverse.requiresCornerReview);XCTAssertTrue(reverse.proposals.isEmpty)
        let unique = doorwayWithCorners([2])
        XCTAssertFalse(RoomFeatureAlignment.discover(candidate:unique,floor:unique).requiresCornerReview)
        XCTAssertFalse(RoomFeatureAlignment.proposals(candidate:unique,floor:unique).isEmpty)
    }
    func testSubThreeCentimetreCornersAreNotMergedIntoFalseUniqueEvidence() {
        let source = doorwayWithCorners([2,2.02]),target = doorwayWithCorners([2.01])
        let found = RoomFeatureAlignment.discover(candidate:source,floor:target)
        XCTAssertTrue(found.requiresCornerReview)
        XCTAssertTrue(found.proposals.isEmpty)
        let reversed = RoomFeatureAlignment.discover(candidate:target,floor:source)
        XCTAssertTrue(reversed.requiresCornerReview)
        XCTAssertTrue(reversed.proposals.isEmpty)
        var reordered = source
        reordered.stories[0].rooms[0].walls.reverse()
        XCTAssertEqual(RoomFeatureAlignment.discover(candidate:reordered,floor:target).proposals.map(\.matches),found.proposals.map(\.matches))
    }
    func testUnjoinedCornerEndpointsRemainAmbiguousRatherThanArbitrarilySnapped() {
        var source = doorwayWithCorners([2])
        source.stories[0].rooms[0].walls[2].segment.start.x += 0.02
        let target = doorwayWithCorners([2.01])
        let found = RoomFeatureAlignment.discover(candidate:source,floor:target)
        XCTAssertTrue(found.requiresCornerReview)
        XCTAssertTrue(found.proposals.isEmpty)
    }
    func testDistinctDoorwayPlacementsRemainAlternativesAndInputOrderIsStable() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let candidate = House(room:room)
        var other = room;other.id = UUID();other.transform = .init(translation:.init(x:8,y:0),rotation:0)
        let floor = House(name:"Repeated room shapes",stories:[.init(index:0,rooms:[room,other])])
        let original = RoomFeatureAlignment.proposals(candidate:candidate,floor:floor)
        for shift in [Point2D.zero,.init(x:8,y:0)] {
            XCTAssertTrue(original.contains {$0.result.transform.translation.distance(to:shift) < 1e-8 && abs($0.result.transform.rotation) < 1e-8})
        }
        var reorderedCandidate = candidate,reorderedFloor = floor
        reorderedCandidate.stories[0].rooms[0].walls.reverse();reorderedCandidate.stories[0].rooms[0].openings.reverse()
        reorderedFloor.stories[0].rooms.reverse()
        for i in reorderedFloor.stories[0].rooms.indices { reorderedFloor.stories[0].rooms[i].walls.reverse();reorderedFloor.stories[0].rooms[i].openings.reverse() }
        let reordered = RoomFeatureAlignment.proposals(candidate:reorderedCandidate,floor:reorderedFloor)
        XCTAssertEqual(original.map(\.matches),reordered.map(\.matches))
        XCTAssertEqual(original.map(\.result),reordered.map(\.result))
        XCTAssertEqual(candidate.allRooms[0],room)
    }
    func testNegativeCoordinatePlacementAndInvalidWorldPointsAreHandled() {
        let candidate = doorwayWithCorners([2])
        var target = candidate
        target.stories[0].rooms[0].transform = .init(translation:.init(x:-7.03,y:-4.02),rotation:0.6)
        let expected = target.stories[0].rooms[0].transform
        XCTAssertTrue(RoomFeatureAlignment.proposals(candidate:candidate,floor:target).contains {$0.result.transform.translation.distance(to:expected.translation) < 1e-8 && abs($0.result.transform.rotation-expected.rotation) < 1e-8})
        target.stories[0].rooms[0].transform.translation.x = .infinity
        XCTAssertTrue(RoomFeatureAlignment.proposals(candidate:candidate,floor:target).isEmpty)
    }
}

final class FeatureSelectionViewportTests:XCTestCase {
    private let bounds = Rect2D(minX:-4,minY:-2,maxX:4,maxY:2)
    private let size = Size2D(width:320,depth:220)
    func testCloseCornersBecomeIndividuallySelectableWithoutMovingEvidence() {
        let points = [Point2D(x:0,y:0),Point2D(x:0.06,y:0)]
        let fit = FeatureSelectionViewport()
        let midpoint = (fit.screen(points[0],bounds:bounds,size:size)+fit.screen(points[1],bounds:bounds,size:size))*0.5
        XCTAssertNil(fit.pick(at:midpoint,points:points,bounds:bounds,size:size))
        let enlarged = fit.zoomed(to:16,at:midpoint,bounds:bounds,size:size)
        for point in points {
            let location = enlarged.screen(point,bounds:bounds,size:size)
            XCTAssertEqual(enlarged.pick(at:location,points:points,bounds:bounds,size:size),point)
            XCTAssertEqual(enlarged.pick(at:location,points:points.reversed(),bounds:bounds,size:size),point)
        }
        XCTAssertEqual(points,[.init(x:0,y:0),.init(x:0.06,y:0)])
    }
    func testZoomKeepsOffCenterAnchorAndFitRestoresCenteredPlan() {
        let point = Point2D(x:1,y:0.5)
        let original = FeatureSelectionViewport()
        let anchor = original.screen(point,bounds:bounds,size:size)
        let zoomed = original.zoomed(to:8,at:anchor,bounds:bounds,size:size)
        XCTAssertLessThan(zoomed.screen(point,bounds:bounds,size:size).distance(to:anchor),1e-10)
        XCTAssertEqual(zoomed.zoomed(to:1,at:anchor,bounds:bounds,size:size),original)
        XCTAssertEqual(original.screen(.zero,bounds:bounds,size:size),.init(x:160,y:110))
    }
    func testPanIsBoundedAndZoomDoesNotBecomeInvalid() {
        let panned = FeatureSelectionViewport(zoom:16,offset:.init(x:1e9,y:-1e9)).bounded(bounds:bounds,size:size)
        XCTAssertEqual(panned.offset,.init(x:2304,y:-1152))
        XCTAssertEqual(FeatureSelectionViewport(zoom:.nan).bounded(bounds:bounds,size:size),.init())
        XCTAssertEqual(panned.zoomed(to:.infinity,at:.zero,bounds:bounds,size:size),panned)
        XCTAssertEqual(panned.zoomed(to:1000,at:.zero,bounds:bounds,size:size).zoom,64)
        XCTAssertNil(panned.pick(at:.init(x:-1e8,y:0),points:[.zero],bounds:bounds,size:size))
    }
}
