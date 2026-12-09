import XCTest
@testable import RoomScanner
final class ProjectFloorMeasurementsTests:XCTestCase {
    func testOverlappingCapturesAndStairVoidsCountOnce() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Landing")
        room.floorPolygon = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:4),.init(x:0,y:4)]
        var duplicate = room;duplicate.id = UUID()
        let opening = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:[.init(x:1,y:1),.init(x:2,y:1),.init(x:2,y:3),.init(x:1,y:3)],sourceElementIDs:[])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Floor",order:0,elevation:nil,house:House(name:"Floor",stories:[.init(index:0,rooms:[room,duplicate])]),sources:[],architecturalFeatures:[opening,opening])
        XCTAssertEqual(floor.areas.observedFloorArea,16,accuracy:1e-8)
        XCTAssertEqual(floor.areas.confirmedStairVoidArea,2,accuracy:1e-8)
        XCTAssertEqual(floor.areas.netFloorArea,14,accuracy:1e-8)
    }
}

extension ProjectFloorMeasurementsTests {
    func testAlternativeObservationRemainsEvidenceButNotAcceptedGeometry() {
        let a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First scan")
        var b = a;b.id = UUID();b.name = "Second scan"
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"Ground",stories:[.init(index:0,rooms:[a,b])]),sources:[])
        XCTAssertEqual(floor.overlappingObservations.count,1)
        floor.alternativeRoomIDs = [b.id]
        XCTAssertEqual(floor.house.allRooms.count,2)
        XCTAssertEqual(floor.architecturalHouse.allRooms.map(\.id),[a.id])
        XCTAssertTrue(floor.overlappingObservations.isEmpty)
        floor.alternativeRoomIDs = []
        XCTAssertEqual(floor.architecturalHouse.allRooms.count,2)
    }
}
