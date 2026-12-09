import XCTest
@testable import RoomScanner
final class EnvelopeOBJWriterTests:XCTestCase {
    func testFaceIDAndFloorElevationAreRetained() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:2,y:1,z:0),.init(x:2,y:3,z:2)],inferred:false)
        let data = try EnvelopeOBJWriter.data(.init(faces:[face]),elevation:3)
        let text = try XCTUnwrap(String(data:data,encoding:.utf8))
        XCTAssertTrue(text.contains("face_"+face.id.uuidString))
        XCTAssertTrue(text.contains("v 0.000000000 4.000000000 0.000000000"))
        XCTAssertTrue(text.contains("f 1 2 3"))
    }
}
