import XCTest
@testable import RoomScanner

final class ArchitecturalFeatureRecognitionTests:XCTestCase {
    private func floor() -> ProjectLayoutRevision.Floor {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom(origin:.zero,width:5,depth:4),name:"Office")
        room.transform = .identity;room.floorPolygon = [.zero,.init(x:5,y:0),.init(x:5,y:4),.init(x:0,y:4)]
        let p:[Point2D] = [.init(x:2,y:2),.init(x:2.4,y:2),.init(x:2.4,y:2.4),.init(x:2,y:2.4)]
        room.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.8,thickness:0.1,confidence:.high) }
        room.openings = [];room.objects = []
        return .init(id:UUID(),name:"Office floor",order:0,elevation:0,house:House(room:room),sources:[])
    }
    func testPillarProposalDoesNotEraseSourceWallsOrCreateARoom() throws {
        let original = floor(),proposals = ArchitecturalFeatureRecognition.candidates(original)
        XCTAssertEqual(proposals.count,1)
        var pillar = try XCTUnwrap(proposals.first)
        XCTAssertEqual(pillar.kind,.column);XCTAssertEqual(pillar.source,.inferred)
        XCTAssertFalse(pillar.partitionsRoom);XCTAssertNil(ArchitecturalFeatureGeometry.column(pillar))
        var proposed = original;proposed.architecturalFeatures = proposals
        XCTAssertEqual(proposed.architecturalHouse,original.house)
        pillar.source = .manuallyConfirmed;pillar.bottomAboveFloor = 0
        proposed.architecturalFeatures = [pillar]
        XCTAssertNotNil(ArchitecturalFeatureGeometry.column(pillar))
        XCTAssertTrue(proposed.architecturalHouse.allRooms[0].walls.isEmpty)
        XCTAssertEqual(proposed.architecturalHouse.allRooms.count,1)
        XCTAssertEqual(proposed.house,original.house)
        let mesh = ProjectArchitecturalMesh.build(proposed)
        XCTAssertTrue(mesh.groups.contains(where:{$0.name.contains("/column_")}))
        XCTAssertEqual(ArchitecturalFeatureRecognition.candidates(proposed).count,0)
    }
    func testSmallRoomAndIncompleteLoopAreNotRecognizedAsPillars() {
        var value = floor();value.house.stories[0].rooms[0].floorPolygon = value.house.allRooms[0].walls.map(\.start)
        XCTAssertTrue(ArchitecturalFeatureRecognition.candidates(value).isEmpty)
        value = floor();value.house.stories[0].rooms[0].walls.removeLast()
        XCTAssertTrue(ArchitecturalFeatureRecognition.candidates(value).isEmpty)
    }
    func testNarrowObservedUndersideNeedsTopAndClearSpaceConfirmation() throws {
        var value = floor();value.house.stories[0].rooms[0].walls = []
        let points:[TechnicalPoint3] = [.init(x:1,y:2.2,z:-1),.init(x:4,y:2.2,z:-1),.init(x:4,y:2.2,z:-1.3),.init(x:1,y:2.2,z:-1.3)]
        value.envelope = .init(faces:[.init(id:UUID(),kind:.ceiling,vertices:points,inferred:false)])
        let beam = try XCTUnwrap(ArchitecturalFeatureRecognition.candidates(value).first)
        XCTAssertEqual(beam.kind,.overheadBeam);XCTAssertNil(beam.topAboveFloor)
        XCTAssertNil(ArchitecturalFeatureGeometry.beam(beam))
        value.house.stories[0].rooms[0].floorPolygon = points.map { .init(x:$0.x,y:-$0.z) }
        XCTAssertTrue(ArchitecturalFeatureRecognition.candidates(value).isEmpty,"A whole narrow corridor ceiling is not a beam")
        value.envelope?.faces[0].inferred = true
        XCTAssertTrue(ArchitecturalFeatureRecognition.candidates(value).isEmpty)
    }
}
