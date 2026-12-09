import XCTest
@testable import RoomScanner

final class EnvelopeFaceProjectionTests:XCTestCase {
    func testInclinedAsymmetricFaceRoundTripPreservesMetresAndElevation() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:2,y:1,z:3),.init(x:6,y:1,z:3),.init(x:6,y:3,z:5),.init(x:2,y:3,z:5)],inferred:false)
        let projection = try XCTUnwrap(EnvelopeFaceProjection(face))
        for point in face.vertices {
            XCTAssertLessThan(try XCTUnwrap(projection.unproject(projection.project(point))).distance(to:point),1e-8)
        }
        XCTAssertEqual(projection.project(face.vertices[1]).distance(to:projection.project(face.vertices[0])),4,accuracy:1e-8)
        let edited = try XCTUnwrap(projection.unproject(.init(x:1,y:1)))
        XCTAssertEqual(abs(edited.y-edited.z+2),0,accuracy:1e-8)
        XCTAssertNil(projection.unproject(.init(x:.nan,y:0)))
    }
}
