import XCTest
@testable import RoomScanner
final class SharedWallEstimatorTests:XCTestCase {
    private func registeredUnequalFaces() -> ProjectLayoutRevision.Floor {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Short face")
        var b = a;b.id = UUID()
        a.story = 0;b.story = 0
        a.floorPolygon = [.init(x:0,y:-3),.init(x:2,y:-3),.init(x:2,y:0),.init(x:0,y:0)]
        b.floorPolygon = [.init(x:0,y:0.24),.init(x:10,y:0.24),.init(x:10,y:3),.init(x:0,y:3)]
        a.floorOutlineSource = .wallBoundary;b.floorOutlineSource = .wallBoundary
        a.transform = .identity;b.transform = .identity
        a.walls = [.init(id:UUID(),segment:.init(start:.zero,end:.init(x:2,y:0)),height:2.5,thickness:0.1,confidence:.high)]
        b.walls = [.init(id:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:10,y:0.24)),height:2.5,thickness:0.1,confidence:.high)]
        a.openings = [];b.openings = []
        let matches = [Point2D.zero,.init(x:1,y:0),.init(x:1,y:1)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
        let records = [a,b].map { room in
            RoomFeatureAlignment.Record(source:.init(kind:.room,itemID:room.id,library:"local"),roomIDs:[room.id],matches:matches,transform:.identity,maximumResidual:0)
        }
        return .init(id:UUID(),name:"Synthetic registered floor",order:0,elevation:0,
            house:House(name:"Synthetic",stories:[.init(index:0,rooms:[a,b])]),sources:records.map(\.source),roomRegistrations:records)
    }
    func testUnequalOverlappingFacesAreIndependentOfRoomEnumeration() throws {
        let floor = registeredUnequalFaces(),before = floor
        let first = SharedWallEstimator.proposals(floor)
        XCTAssertEqual(first.count,1)
        XCTAssertEqual(try XCTUnwrap(first.first?.thickness),0.24,accuracy:1e-8)
        var reversed = floor;reversed.house.stories[0].rooms.reverse()
        let second = SharedWallEstimator.proposals(reversed)
        XCTAssertEqual(first.map { Set($0.wallIDs) },second.map { Set($0.wallIDs) })
        XCTAssertEqual(first.map(\.thickness),second.map(\.thickness))
        XCTAssertEqual(floor,before)
    }
    func testInterveningRoomSpaceIsNotMeasuredAsWallThickness() throws {
        var floor = registeredUnequalFaces()
        var corridor = floor.house.stories[0].rooms[0]
        corridor.id = UUID();corridor.walls = [];corridor.openings = []
        // A narrow occupied strip crossing the entire candidate gap must block
        // even though the gap's midpoint is outside that strip.
        corridor.floorPolygon = [.init(x:0,y:0.02),.init(x:2,y:0.02),.init(x:2,y:0.04),.init(x:0,y:0.04)]
        floor.house.stories[0].rooms.append(corridor)
        let before = floor
        let review = try XCTUnwrap(SharedWallEstimator.reviews(floor).first)
        XCTAssertEqual(review.reason,.roomSpaceBetweenFaces)
        XCTAssertEqual(review.blockingRoomIDs,[corridor.id])
        XCTAssertNil(review.measurement.thickness)
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
        XCTAssertEqual(floor,before)
        // Occupied geometry on another storey is not an obstruction here.
        corridor.story = 1
        floor.house.stories[0].rooms.removeLast()
        floor.house.stories.append(.init(index:1,rooms:[corridor],floorElevation:3))
        XCTAssertEqual(try XCTUnwrap(SharedWallEstimator.proposals(floor).first?.thickness),0.24,accuracy:1e-8)
    }
    func testOwnRoomInteriorAcrossGapRejectsThicknessWithoutChangingEvidence() throws {
        var floor = registeredUnequalFaces()
        floor.house.stories[0].rooms[0].floorPolygon = [.init(x:0,y:-3),.init(x:2,y:-3),.init(x:2,y:0.1),.init(x:0,y:0.1)]
        // The polygon occupies both sides of its purported boundary already;
        // reject during inward-normal qualification, before gap sampling.
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
    }
    func testFacesOnSeparateStoreysCannotEstablishSharedWallThickness() {
        var floor = registeredUnequalFaces()
        var rooms = floor.house.stories[0].rooms;rooms.reverse()
        rooms[1].story = 1
        floor.house.stories = [.init(index:0,rooms:[rooms[0]],floorElevation:0),.init(index:1,rooms:[rooms[1]],floorElevation:3)]
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
    }
    func testConfirmedOverheadFaceIsExcludedWithoutErasingItsObservation() {
        var floor = registeredUnequalFaces();floor.house.stories[0].rooms.reverse()
        let wall = floor.house.allRooms[0].walls[0],source = floor.house
        floor.architecturalFeatures = [.init(id:UUID(),kind:.overheadBeam,source:.manuallyConfirmed,
            footprint:[.zero,.init(x:2,y:0),.init(x:2,y:0.2),.init(x:0,y:0.2)],
            bottomAboveFloor:2,topAboveFloor:2.5,sourceElementIDs:[wall.id])]
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
        XCTAssertEqual(floor.house,source)
    }
    func testValidWideWallEstimatesRemainRotationInvariant() throws {
        var floor = registeredUnequalFaces()
        floor.house.stories[0].rooms[1].walls[0].segment = .init(start:.init(x:0,y:0.6),end:.init(x:10,y:0.6))
        floor.house.stories[0].rooms[1].floorPolygon = [.init(x:0,y:0.6),.init(x:10,y:0.6),.init(x:10,y:3),.init(x:0,y:3)]
        for angle in [0.0,Double.pi/4,Double.pi/2,Double.pi,Double.pi*1.7] {
            let transform = Transform2D(translation:.init(x:7,y:-3),rotation:angle)
            var rotated = floor
            for ri in rotated.house.stories[0].rooms.indices {
                rotated.house.stories[0].rooms[ri].transform = transform
            }
            // These are synthetic source-to-floor feature matches, never a
            // scanner-accuracy assertion or an assumed-width placement.
            for i in rotated.roomRegistrations!.indices {
                rotated.roomRegistrations?[i].matches = floor.roomRegistrations![i].matches.map { .init(local:$0.local,floor:transform.apply($0.local)) }
                rotated.roomRegistrations?[i].transform = transform
            }
            let estimate = try XCTUnwrap(SharedWallEstimator.proposals(rotated).first)
            XCTAssertEqual(try XCTUnwrap(estimate.thickness),0.6,accuracy:1e-8)
        }
    }
    func testIndependentOpposingFacesAndPresetRejection() {
        let a = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.init(x:0,y:0),end:.init(x:4,y:0)),inward:.init(x:0,y:-1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        var b = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),inward:.init(x:0,y:1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        XCTAssertEqual(SharedWallEstimator.estimate(a,b).thickness ?? 0,0.24,accuracy:1e-8)
        b.independentlyRegistered = false
        XCTAssertNil(SharedWallEstimator.estimate(a,b).thickness)
        b.independentlyRegistered = true;b.registrationResidual = 0.2
        XCTAssertNil(SharedWallEstimator.estimate(a,b).thickness)
    }
    func testFaceNormalsMustBeUnitAndPerpendicularToTheirOwnObservedEdges() {
        var a = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),inward:.init(x:0,y:-1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0)
        var b = a;b.roomID = UUID();b.wallID = UUID();b.segment = .init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24));b.inward = .init(x:0,y:1)
        XCTAssertNil(SharedWallEstimator.evaluate(a,b).reason)
        for normal in [Point2D(x:0,y:-2),.init(x:0.6,y:-0.8),.init(x:0,y:0)] {
            a.inward = normal
            XCTAssertEqual(SharedWallEstimator.evaluate(a,b).reason,.invalidGeometry)
            XCTAssertNil(SharedWallEstimator.estimate(a,b).thickness)
        }
        a.inward = .init(x:0,y:-1);b.inward = .init(x:0.6,y:0.8)
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b).reason,.invalidGeometry)
    }
    func testLockedMeasurementSurvivesCompetingEstimate() {
        let wall = UUID(),room = UUID()
        let measurement = SharedWallMeasurement(roomIDs:[room],wallIDs:[wall],thickness:0.24,source:.manuallyVerified,locked:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:nil,house:House(name:"Ground",stories:[]),sources:[],wallMeasurements:[measurement])
        var competing = measurement;competing.thickness = 0.1;competing.source = .estimatedFromBothRooms;competing.locked = false
        XCTAssertThrowsError(try LayoutMeasurementResolution.merging(competing,into:floor))
    }
}

extension SharedWallEstimatorTests {
    func testSameValueEstimateCannotRemoveManualLock() throws {
        let wall = UUID(),manual = SharedWallMeasurement(roomIDs:[UUID()],wallIDs:[wall],thickness:0.24,source:.manuallyVerified,locked:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:nil,house:House(name:"Ground",stories:[]),sources:[],wallMeasurements:[manual])
        var estimate = manual;estimate.source = .estimatedFromBothRooms;estimate.locked = false
        XCTAssertEqual(try LayoutMeasurementResolution.merging(estimate,into:floor),floor)
    }
}

extension SharedWallEstimatorTests {
    func testAcceptedThicknessReachesResolvedGeometryWithoutChangingEvidence() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let wall = try XCTUnwrap(room.walls.first)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let original = floor.house
        // A confirmed value equal to the old visual preset must still be explicit.
        floor.wallMeasurements = [.init(roomIDs:[room.id],wallIDs:[wall.id],thickness:FloorPlan.defaultWallThickness,source:.manuallyVerified,locked:true)]
        let resolved = try XCTUnwrap(HouseWallGraph(house:floor.architecturalHouse).walls.first { $0.sourceWallIds.contains(wall.id) })
        XCTAssertEqual(resolved.thickness,FloorPlan.defaultWallThickness,accuracy:1e-8)
        XCTAssertEqual(resolved.thicknessSource,.entered)
        XCTAssertEqual(floor.house,original)
        floor.wallMeasurements = [.init(roomIDs:[room.id],wallIDs:[wall.id],thickness:0.31,source:.manuallyVerified,locked:true)]
        let changed = try XCTUnwrap(HouseWallGraph(house:floor.architecturalHouse).walls.first { $0.sourceWallIds.contains(wall.id) })
        XCTAssertEqual(changed.thickness,0.31,accuracy:1e-8)
        XCTAssertEqual(floor.house.allRooms[0].walls,room.walls)
    }
    func testWrongRoomMeasurementCannotOverrideWall() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let wall = try XCTUnwrap(room.walls.first)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[],wallMeasurements:[.init(roomIDs:[UUID()],wallIDs:[wall.id],thickness:0.31,source:.manuallyVerified,locked:true)])
        XCTAssertEqual(floor.architecturalHouse,floor.house)
    }
}

extension SharedWallEstimatorTests {
    func testRegistrationRequiredBeforeOfferingFinishedFaceEstimate() throws {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"A")
        var b = a;b.id = UUID()
        let wa = UUID(),wb = UUID()
        a.floorPolygon = [.init(x:0,y:-3),.init(x:4,y:-3),.init(x:4,y:0),.init(x:0,y:0)]
        b.floorPolygon = [.init(x:0,y:0.24),.init(x:4,y:0.24),.init(x:4,y:3),.init(x:0,y:3)]
        a.floorOutlineSource = .wallBoundary;b.floorOutlineSource = .wallBoundary
        a.transform = .identity;b.transform = .identity
        a.walls = [.init(id:wa,segment:.init(start:.init(x:0,y:0),end:.init(x:4,y:0)),height:2.5,thickness:0.1,confidence:.high)]
        b.walls = [.init(id:wb,segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),height:2.5,thickness:0.1,confidence:.high)]
        a.openings = [];b.openings = []
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"Ground",stories:[.init(index:0,rooms:[a,b])]),sources:[])
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
        let matches = [Point2D.zero,.init(x:1,y:0),.init(x:1,y:1)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
        floor.roomRegistrations = [a,b].map { room in .init(source:.init(kind:.room,itemID:room.id,library:"local"),roomIDs:[room.id],matches:matches,transform:.identity,maximumResidual:0) }
        floor.sources = (floor.roomRegistrations ?? []).map(\.source)
        XCTAssertEqual(try XCTUnwrap(SharedWallEstimator.proposals(floor).first?.thickness),0.24,accuracy:1e-8)
        floor.roomRegistrations?[1].maximumResidual = 0.1
        XCTAssertTrue(SharedWallEstimator.proposals(floor).isEmpty)
    }
}

extension SharedWallEstimatorTests {
    func testOccupiedRecessBetweenSampleRaysRejectsEntireWallEstimate() throws {
        var floor = registeredUnequalFaces()
        var recess = floor.house.stories[0].rooms[0]
        recess.id = UUID()
        recess.walls = []
        recess.floorPolygon = [.init(x:0.15,y:0.03), .init(x:0.29,y:0.03),
                               .init(x:0.29,y:0.21), .init(x:0.15,y:0.21)]
        floor.house.stories[0].rooms.append(recess)
        let result = try XCTUnwrap(SharedWallEstimator.reviews(floor).first)
        XCTAssertEqual(result.reason, .roomSpaceBetweenFaces)
        XCTAssertEqual(result.blockingRoomIDs, [recess.id])
        XCTAssertNil(result.measurement.thickness)
    }

    func testTaperedOverlapIsSymmetricAndRejectsCrossingBeforeFirstSample() throws {
        let a = SharedWallEstimator.Face(roomID: UUID(), wallID: UUID(), segment: .init(start: .zero, end: .init(x:4,y:0)),
            inward: .init(x:0,y:-1), bottom: 0, top: 2.5, openings: [], independentlyRegistered: true, registrationResidual: 0)
        var b = a
        b.roomID = UUID()
        b.wallID = UUID()
        b.segment = .init(start: .init(x:0.2,y:0.24), end: .init(x:5,y:0.26))
        b.inward = b.segment.leftNormal
        let forward = try XCTUnwrap(SharedWallEstimator.estimate(a,b).thickness)
        XCTAssertEqual(forward, try XCTUnwrap(SharedWallEstimator.estimate(b,a).thickness), accuracy: 1e-10)
        b.segment = .init(start: .init(x:0,y:-0.001), end: .init(x:4,y:0.04))
        b.inward = b.segment.leftNormal
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b).reason, .wrongSide)
    }
}
