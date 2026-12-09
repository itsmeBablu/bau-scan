import XCTest
@testable import RoomScanner
final class EnvelopeRegistrationTests:XCTestCase {
    func testRigidThreeDimensionalRegistrationAndScaleRejection() throws {
        let source:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:0,y:1,z:2)]
        let target = source.map { TechnicalPoint3(x:3-$0.z,y:4+$0.y,z:5+$0.x) }
        let result = try EnvelopeRegistration.solve(zip(source,target).map { .init(survey:$0.0,architecture:$0.1) })
        for i in source.indices { XCTAssertLessThan(result.apply(source[i]).distance(to:target[i]),1e-8) }
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:source,inferred:false,originalVertices:source)
        let transformed = result.apply(.init(faces:[face]))
        XCTAssertEqual(transformed.faces[0].originalVertices,transformed.faces[0].vertices)
        XCTAssertEqual(result.apply(source[0]).distance(to:result.apply(source[2])),source[0].distance(to:source[2]),accuracy:1e-8)
        var scaled = target;scaled[1].z += 1
        XCTAssertThrowsError(try EnvelopeRegistration.solve(zip(source,scaled).map { .init(survey:$0.0,architecture:$0.1) }))
        XCTAssertThrowsError(try EnvelopeRegistration.solve(Array(zip(source,target).prefix(2)).map { .init(survey:$0.0,architecture:$0.1) }))
    }
}
