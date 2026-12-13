import XCTest
import simd
@testable import RoomScanner
final class EnvelopeRegistrationTests:XCTestCase {
    func testPlanarCornersAndHalfTurnStillProduceProperRigidPose() throws {
        let points:[TechnicalPoint3] = [.init(x:-2,y:0,z:-1),.init(x:2,y:0,z:-1),.init(x:2,y:0,z:1),.init(x:-2,y:0,z:1)]
        for angle in [0.0,Double.pi,Double.pi-0.00001,-2.4] {
            let rotation = simd_double3x3(simd_quatd(angle:angle,axis:simd_normalize(SIMD3<Double>(1,2,-1))))
            let matches = points.map { point -> EnvelopeRegistration.Match in
                let p = rotation*SIMD3(point.x,point.y,point.z)+SIMD3(100,-3,20)
                return .init(survey:point,architecture:.init(x:p.x,y:p.y,z:p.z))
            }
            let result = try EnvelopeRegistration.solve(matches)
            XCTAssertEqual(simd_determinant(result.rotation),1,accuracy:1e-10)
            XCTAssertLessThan(result.maximumResidual,1e-8)
            for match in matches { XCTAssertLessThan(result.apply(match.survey).distance(to:match.architecture),1e-8) }
        }
    }
    func testRedundantNoisyPointsFitTogetherIndependentOfOrder() throws {
        let points:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:2,y:0,z:0),.init(x:0,y:2,z:0),.init(x:2,y:2,z:1),.init(x:0,y:0,z:2)]
        let r = simd_double3x3(simd_quatd(angle:0.7,axis:simd_normalize(SIMD3<Double>(1,2,3))))
        let translation = SIMD3<Double>(3,4,-2)
        let matches = points.enumerated().map { index,p -> EnvelopeRegistration.Match in
            var value = r*SIMD3(p.x,p.y,p.z)+translation
            value[index%3] += index%2 == 0 ? 0.008 : -0.008
            return .init(survey:p,architecture:.init(x:value.x,y:value.y,z:value.z))
        }
        // The first three are collinear; redundant evidence still defines a pose.
        let fit = try EnvelopeRegistration.solve(matches)
        let reversed = try EnvelopeRegistration.solve(Array(matches.reversed()))
        XCTAssertLessThan(fit.maximumResidual,0.015)
        for p in points { XCTAssertLessThan(fit.apply(p).distance(to:reversed.apply(p)),1e-10) }
        XCTAssertEqual(fit.apply(points[0]).distance(to:fit.apply(points[4])),points[0].distance(to:points[4]),accuracy:1e-10)
        let exact = r*SIMD3(points[4].x,points[4].y,points[4].z)+translation
        XCTAssertLessThan(fit.apply(points[4]).distance(to:.init(x:exact.x,y:exact.y,z:exact.z)),0.015)
    }
    func testReflectionScaleAndInsufficientSpreadRemainRejected() {
        let points:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:0,y:2,z:0),.init(x:0,y:0,z:2)]
        XCTAssertThrowsError(try EnvelopeRegistration.solve(points.map {.init(survey:$0,architecture:.init(x:-$0.x,y:$0.y,z:$0.z))}))
        XCTAssertThrowsError(try EnvelopeRegistration.solve(points.map {.init(survey:$0,architecture:.init(x:$0.x*1.1,y:$0.y*1.1,z:$0.z*1.1))}))
        let line = (0..<5).map { TechnicalPoint3(x:Double($0),y:0,z:0) }
        XCTAssertThrowsError(try EnvelopeRegistration.solve(line.map {.init(survey:$0,architecture:$0)}))
    }
    func testHistoricalFirstThreeResidualStillValidatesWithoutRewritingFaces() throws {
        let source:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:0,y:2,z:0),.init(x:1,y:1,z:1)]
        let matches = source.enumerated().map { i,p in EnvelopeRegistration.Match(survey:p,architecture:.init(x:p.x+3+(i == 3 ? 0.02 : 0),y:p.y+4,z:p.z+5)) }
        let record = EnvelopeRegistration.Record(source:.init(kind:.technicalRoom,itemID:UUID(),library:"local"),matches:matches,maximumResidual:0.02)
        try record.validate()
        let bytes = try JSONEncoder().encode(record)
        let restored = try JSONDecoder().decode(EnvelopeRegistration.Record.self,from:bytes)
        try restored.validate();XCTAssertEqual(record,restored)
        var tampered = record;tampered.maximumResidual = 0.04
        XCTAssertThrowsError(try tampered.validate())
    }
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
