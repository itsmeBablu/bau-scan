import XCTest
@testable import RoomScanner
final class ArchitecturalFeatureTests:XCTestCase {
    func testBeamRequiresVerticalEvidenceAndSpaceBelow() {
        let beam = ArchitecturalFeature.classifyVertical(id:UUID(),footprint:[],bottom:2.1,top:2.5,continuousSpaceBelowObserved:true,sourceIDs:[])
        XCTAssertEqual(beam.kind,.overheadBeam);XCTAssertFalse(beam.partitionsRoom)
        let unknown = ArchitecturalFeature.classifyVertical(id:UUID(),footprint:[],bottom:nil,top:nil,continuousSpaceBelowObserved:true,sourceIDs:[])
        XCTAssertEqual(unknown.kind,.unresolved)
        let low = ArchitecturalFeature.classifyVertical(id:UUID(),footprint:[],bottom:0,top:2.5,continuousSpaceBelowObserved:false,sourceIDs:[])
        XCTAssertEqual(low.kind,.unresolved)
    }
    func testStairVoidDeduplicatedAndLandingRetained() {
        let floor:[Point2D] = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:4),.init(x:0,y:4)]
        let void:[Point2D] = [.init(x:1,y:1),.init(x:2,y:1),.init(x:2,y:3),.init(x:1,y:3)]
        let opening = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:void,sourceElementIDs:[])
        XCTAssertEqual(ArchitecturalFloorArea.net(boundary:floor,features:[opening,opening]),14,accuracy:1e-8)
        var landing = opening;landing.kind = .landing
        XCTAssertEqual(ArchitecturalFloorArea.net(boundary:floor,features:[landing]),16,accuracy:1e-8)
    }
}

extension ArchitecturalFeatureTests {
    func testBeamInterpretationNeverErasesCaptureWall() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let wall = try XCTUnwrap(room.walls.first)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:nil,house:House(room:room),sources:[])
        floor.architecturalFeatures = [.init(id:UUID(),kind:.overheadBeam,source:.manuallyConfirmed,footprint:[],sourceElementIDs:[wall.id])]
        XCTAssertEqual(floor.house.allRooms[0].walls,room.walls)
        XCTAssertFalse(floor.architecturalHouse.allRooms[0].walls.contains { $0.id == wall.id })
        floor.architecturalFeatures = []
        XCTAssertEqual(floor.architecturalHouse,floor.house)
    }
}
