import XCTest
@testable import RoomScanner
final class EnvelopeOpeningCutsTests:XCTestCase {
    func testRoofWindowRemovesActualInclinedArea() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        let opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:true)
        let polygons = try EnvelopeOpeningCuts.polygons(face:face,openings:[opening])
        let area = polygons.reduce(0.0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:$1,inferred:false).area }
        XCTAssertEqual(area,15*sqrt(2),accuracy:1e-8)
    }
}
