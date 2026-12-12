import XCTest
@testable import RoomScanner

final class ObservedEnvelopeSeamsTests:XCTestCase {
    func testSupportedShallowSlopeSeamDoesNotDependOnProjectionIterationCount() throws {
        let rise = tan(5 * Double.pi/180)
        let floor = ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:[.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:2,y:0,z:2),.init(x:0,y:0,z:2)],inferred:false)
        let slope = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:rise*0.01,z:0.01),.init(x:2,y:rise*0.01,z:0.01),.init(x:2,y:rise*2,z:2),.init(x:0,y:rise*2,z:2)],inferred:false)
        let repaired = ObservedEnvelopeSeams.reconcile([floor,slope])
        let a = try XCTUnwrap(repaired.first(where:{$0.id == floor.id})),b = try XCTUnwrap(repaired.first(where:{$0.id == slope.id}))
        XCTAssertEqual(a.vertices[0],b.vertices[0]);XCTAssertEqual(a.vertices[1],b.vertices[1])
        XCTAssertEqual(b.vertices[0].y,0,accuracy:1e-8);XCTAssertEqual(b.vertices[0].z,0,accuracy:1e-8)
        XCTAssertEqual(b.originalVertices,slope.vertices)
        XCTAssertEqual(repaired,ObservedEnvelopeSeams.reconcile([slope,floor]))
        XCTAssertEqual(repaired,ObservedEnvelopeSeams.reconcile(repaired))
    }
    func testSupportedPerpendicularSeamUsesSharedCornersAndRetainsOriginals() throws {
        let floor = ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:[.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:2,y:0,z:2),.init(x:0,y:0,z:2)],inferred:false)
        let wall = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0.01,z:0),.init(x:2,y:0.01,z:0),.init(x:2,y:2,z:0),.init(x:0,y:2,z:0)],inferred:false)
        let repaired = ObservedEnvelopeSeams.reconcile([floor,wall])
        let a = try XCTUnwrap(repaired.first(where:{$0.id == floor.id})),b = try XCTUnwrap(repaired.first(where:{$0.id == wall.id}))
        XCTAssertEqual(b.vertices[0],a.vertices[0]);XCTAssertEqual(b.vertices[1],a.vertices[1])
        XCTAssertEqual(b.originalVertices,wall.vertices)
        XCTAssertEqual(repaired,ObservedEnvelopeSeams.reconcile([wall,floor]))
        XCTAssertEqual(repaired,ObservedEnvelopeSeams.reconcile(repaired))
        XCTAssertTrue(repaired.allSatisfy(ArchitecturalEnvelope.validPolygon))
    }
    func testUnmatchedLargeGapAndAmbiguousEdgesAreNotBridged() {
        let a = ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:[.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:2,y:0,z:2),.init(x:0,y:0,z:2)],inferred:false)
        let b = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0.1,z:0),.init(x:2,y:0.1,z:0),.init(x:2,y:2,z:0),.init(x:0,y:2,z:0)],inferred:false)
        let result = ObservedEnvelopeSeams.reconcile([a,b])
        XCTAssertTrue(result.contains(a));XCTAssertTrue(result.contains(b))
        XCTAssertTrue(ArchitecturalEnvelope(faces:result).analyze().missingOrInferredBoundary)
    }
}
