import XCTest
@testable import RoomScanner
final class InclinedOpeningTests:XCTestCase {
    func testInclinedWindowDimensionsAreNotProjectedDimensions() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let d = 1/sqrt(2.0)
        let opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:1.2+d,z:0.2+d),.init(x:1,y:1.2+d,z:0.2+d)],confirmed:true)
        let result = try opening.measure(host:face)
        XCTAssertEqual(result.width,1,accuracy:1e-8);XCTAssertEqual(result.height,1,accuracy:1e-8)
        XCTAssertEqual(result.projectedBoundary[1].distance(to:result.projectedBoundary[2]),d,accuracy:1e-8)
        var missing = opening;missing.corners.removeLast()
        XCTAssertThrowsError(try missing.measure(host:face))
        var floating = opening;floating.corners[0].y += 0.2
        XCTAssertThrowsError(try floating.measure(host:face))
    }
}

extension InclinedOpeningTests {
    func testDetectedRoofWindowRequiresUniqueObservedInclinedHost() {
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let observation = ArchitecturalEnvelope.Face(id:UUID(),kind:.window,vertices:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:2.2,z:1.2),.init(x:1,y:2.2,z:1.2)],inferred:false)
        let proposals = InclinedOpening.proposals(observations:[observation],envelope:.init(faces:[host]))
        XCTAssertEqual(proposals.count,1);XCTAssertEqual(proposals.first?.id,observation.id)
        XCTAssertEqual(proposals.first?.confirmed,false)
        var duplicate = host;duplicate.id = UUID()
        XCTAssertTrue(InclinedOpening.proposals(observations:[observation],envelope:.init(faces:[host,duplicate])).isEmpty)
        var furniture = observation;furniture.kind = .overhead
        XCTAssertTrue(InclinedOpening.proposals(observations:[furniture],envelope:.init(faces:[host])).isEmpty)
    }
}
