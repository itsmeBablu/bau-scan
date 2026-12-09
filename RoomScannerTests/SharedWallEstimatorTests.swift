import XCTest
@testable import RoomScanner
final class SharedWallEstimatorTests:XCTestCase {
    func testIndependentOpposingFacesAndPresetRejection() {
        let a = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.init(x:0,y:0),end:.init(x:4,y:0)),inward:.init(x:0,y:-1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        var b = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),inward:.init(x:0,y:1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        XCTAssertEqual(SharedWallEstimator.estimate(a,b).thickness ?? 0,0.24,accuracy:1e-8)
        b.independentlyRegistered = false
        XCTAssertNil(SharedWallEstimator.estimate(a,b).thickness)
        b.independentlyRegistered = true;b.registrationResidual = 0.2
        XCTAssertNil(SharedWallEstimator.estimate(a,b).thickness)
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
