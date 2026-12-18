import XCTest
@testable import RoomScanner

final class WallThicknessConsistencyTests:XCTestCase {
    private func floor(thickness:Double) -> ProjectLayoutRevision.Floor {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"A")
        var b = a;b.id = UUID();b.name = "B"
        a.floorPolygon = [.init(x:0,y:-3),.init(x:4,y:-3),.init(x:4,y:0),.init(x:0,y:0)]
        b.floorPolygon = [.init(x:0,y:0.24),.init(x:4,y:0.24),.init(x:4,y:3),.init(x:0,y:3)]
        a.transform = .identity;b.transform = .identity
        a.walls = [.init(id:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),height:2.5,thickness:0.1,confidence:.high)]
        b.walls = [.init(id:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),height:2.5,thickness:0.1,confidence:.high)]
        a.openings = [];b.openings = []
        let value = SharedWallMeasurement(roomIDs:[a.id,b.id],wallIDs:[a.walls[0].id,b.walls[0].id],thickness:thickness,source:.manuallyVerified,locked:true)
        return .init(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"Ground",stories:[.init(index:0,rooms:[a,b])]),sources:[],wallMeasurements:[value])
    }
    func testStoredMeasurementAndResolvedGraphAgreeWithoutChangingNetRoomGeometry() throws {
        let floor = floor(thickness:0.24),original = floor.house,derived = floor.architecturalHouse
        XCTAssertTrue(derived.allRooms.flatMap(\.walls).allSatisfy { $0.thickness == 0.24 && $0.thicknessProvenance == .manuallyVerified })
        let graph = HouseWallGraph(house:derived)
        XCTAssertEqual(graph.walls.count,1)
        let wall = try XCTUnwrap(graph.walls.first)
        XCTAssertEqual(wall.thickness,0.24,accuracy:1e-10)
        XCTAssertEqual(wall.thicknessSource,.entered)
        XCTAssertTrue(WallThicknessReview.issues(floor).isEmpty)
        XCTAssertEqual(derived.allRooms.map(\.floorPolygon),original.allRooms.map(\.floorPolygon))
        XCTAssertEqual(derived.allRooms.flatMap { $0.walls.map(\.segment) },original.allRooms.flatMap { $0.walls.map(\.segment) })
        XCTAssertEqual(floor.house,original)
    }
    func testConflictingLockedThicknessIsReportedAndNeverMovesTheCapturedFaces() throws {
        let floor = floor(thickness:0.4),original = floor.house
        let issue = try XCTUnwrap(WallThicknessReview.issues(floor).first)
        XCTAssertEqual(issue.observedFaceGap,0.24,accuracy:1e-10)
        XCTAssertEqual(issue.resolvedThickness,0.4,accuracy:1e-10)
        XCTAssertEqual(issue.sourceWallIDs.count,2)
        XCTAssertEqual(floor.wallMeasurements?.first?.thickness,0.4)
        XCTAssertTrue(floor.wallMeasurements?.first?.locked == true)
        XCTAssertEqual(floor.house,original)
        XCTAssertEqual(floor.architecturalHouse.allRooms.map(\.floorPolygon),original.allRooms.map(\.floorPolygon))
        XCTAssertTrue(ProjectFloorReview.messages(floor).contains { $0.contains(issue.id) })
    }
}

extension WallThicknessConsistencyTests {
    func testDirectFieldEntryCannotReplaceLockedLengthOrChangeTolerance() throws {
        let original = floor(thickness: 0.24)
        let id = try XCTUnwrap(original.house.allRooms.first?.walls.first?.id)
        let saved = try LayoutMeasurementResolution.recordingLength(.init(wallID: id, metres: 4.01, tolerance: 0.005), in: original)
        XCTAssertEqual(try LayoutMeasurementResolution.recordingLength(.init(wallID: id, metres: 4.01), in: saved), saved)
        XCTAssertThrowsError(try LayoutMeasurementResolution.recordingLength(.init(wallID: id, metres: 1), in: saved))
        XCTAssertThrowsError(try LayoutMeasurementResolution.recordingLength(.init(wallID: UUID(), metres: 1), in: saved))
        XCTAssertThrowsError(try LayoutMeasurementResolution.recordingLength(.init(wallID: id, metres: .nan), in: saved))
        XCTAssertEqual(saved.house, original.house)
        XCTAssertEqual(saved.wallMeasurements, original.wallMeasurements)
    }
}
