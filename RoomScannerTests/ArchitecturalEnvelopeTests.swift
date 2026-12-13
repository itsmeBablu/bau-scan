import XCTest
@testable import RoomScanner
final class ArchitecturalEnvelopeTests:XCTestCase {
    func testKnownGableAndMissingFace() throws {
        typealias P = TechnicalPoint3
        func p(_ x:Double,_ y:Double,_ z:Double) -> P { .init(x:x,y:y,z:z) }
        let a=p(0,0,0),b=p(4,0,0),c=p(4,1,0),d=p(2,3,0),e=p(0,1,0)
        let A=p(0,0,5),B=p(4,0,5),C=p(4,1,5),D=p(2,3,5),E=p(0,1,5)
        func f(_ kind:ArchitecturalEnvelope.Face.Kind,_ points:[P]) -> ArchitecturalEnvelope.Face { .init(id:UUID(),kind:kind,vertices:points,inferred:false) }
        let faces = [f(.wall,[a,b,c,d,e]),f(.wall,[E,D,C,B,A]),f(.floor,[a,A,B,b]),f(.wall,[b,B,C,c]),f(.slope,[c,C,D,d]),f(.slope,[d,D,E,e]),f(.wall,[e,E,A,a])]
        let envelope = ArchitecturalEnvelope(faces:faces)
        XCTAssertEqual(try XCTUnwrap(envelope.analyze().volume),40,accuracy:1e-8)
        // Raise both ridge ends through the same axis projection used by the
        // 3D editor. Incident gables/slopes stay planar and share their corners.
        let camera = EnvelopeCornerProjection(yaw:-Double.pi/4,pitch:.pi/6)
        var roof = faces[4].vertices
        for i in [2,3] {
            let target = TechnicalPoint3(x:roof[i].x,y:roof[i].y+0.5,z:roof[i].z)
            roof[i] = try XCTUnwrap(camera.moved(roof[i],by:camera.project(target)-camera.project(roof[i]),along:.y))
        }
        let raised = try envelope.replacing(faceID:faces[4].id,vertices:roof,openings:[])
        XCTAssertEqual(try XCTUnwrap(raised.analyze().volume),45,accuracy:1e-8)
        for i in [0,1,4,5] { XCTAssertEqual(raised.faces[i].originalVertices,faces[i].vertices) }
        XCTAssertEqual(envelope.faces,faces)
        XCTAssertEqual(try XCTUnwrap(faces[4].slopeFromHorizontal),45,accuracy:1e-8)
        let junctions = envelope.junctionMeasurements()
        XCTAssertEqual(junctions.filter { $0.kind == "Wall-to-slope" }.count,2)
        for junction in junctions where junction.kind == "Wall-to-slope" {
            XCTAssertEqual(junction.interiorAngleDegrees,135,accuracy:1e-8)
            XCTAssertEqual(junction.heightAboveFloor,1,accuracy:1e-8)
        }
        let ridge = try XCTUnwrap(junctions.first { $0.kind == "Ridge" })
        XCTAssertEqual(ridge.heightAboveFloor,3,accuracy:1e-8)
        XCTAssertEqual(ridge.interiorAngleDegrees,90,accuracy:1e-8)
        XCTAssertTrue(ArchitecturalEnvelope(faces:Array(faces.dropLast())).junctionMeasurements().isEmpty)
        XCTAssertNil(ArchitecturalEnvelope(faces:Array(faces.dropLast())).analyze().volume)
        var shifted = envelope
        for i in shifted.faces.indices { for j in shifted.faces[i].vertices.indices { shifted.faces[i].vertices[j].y += 6 } }
        XCTAssertEqual(shifted.junctionMeasurements().first(where:{$0.kind == "Ridge"})?.heightAboveFloor,3)
        var subdivided = envelope
        // The opposite slope keeps its full ridge edge. This slope has two
        // observed ridge segments after crossing mesh-anchor boundaries.
        subdivided.faces[4].vertices.insert(.init(x:2,y:3,z:2.5),at:3)
        XCTAssertEqual(try XCTUnwrap(subdivided.analyze().volume),40,accuracy:1e-8)
        var gap = subdivided;gap.faces[4].vertices[3].y += 0.02
        XCTAssertNil(gap.analyze().volume)
        var inferred = envelope; inferred.faces[4].inferred = true
        XCTAssertNil(inferred.analyze().volume)
    }
}

extension ArchitecturalEnvelopeTests {
    func testWarpedFaceCannotEstablishDefinitiveVolume() {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.ceiling,vertices:[.init(x:0,y:2,z:0),.init(x:2,y:2,z:0),.init(x:2,y:2.4,z:2),.init(x:0,y:2,z:2)],inferred:false)
        XCTAssertNil(ArchitecturalEnvelope(faces:[face]).analyze().volume)
        XCTAssertTrue(ArchitecturalEnvelope(faces:[face]).analyze().missingOrInferredBoundary)
    }
}

extension ArchitecturalEnvelopeTests {
    func testSharedCornerEditsRetainOriginalAndRejectWarpedNeighbors() throws {
        let a = TechnicalPoint3(x:0,y:0,z:0),b = TechnicalPoint3(x:2,y:0,z:0),c = TechnicalPoint3(x:2,y:2,z:0),d = TechnicalPoint3(x:0,y:2,z:0)
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[a,b,c,d],inferred:false)
        let side = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[b,.init(x:2,y:0,z:2),.init(x:2,y:2,z:2),c],inferred:false)
        let envelope = ArchitecturalEnvelope(faces:[face,side])
        var moved = face.vertices;moved[1].y = 0.2
        let revised = try envelope.replacing(faceID:face.id,vertices:moved,openings:[])
        XCTAssertEqual(revised.faces[1].vertices[0],moved[1])
        XCTAssertEqual(revised.faces[0].originalVertices,face.vertices)
        XCTAssertEqual(revised.faces[1].originalVertices,side.vertices)
        XCTAssertEqual(envelope.faces[0].vertices,face.vertices)
        moved = face.vertices;moved[1].z = 0.3
        XCTAssertThrowsError(try envelope.replacing(faceID:face.id,vertices:moved,openings:[]))
    }
}
