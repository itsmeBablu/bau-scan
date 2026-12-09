import XCTest
@testable import RoomScanner

final class ObservedPlaneFitTests:XCTestCase {
    func testNoisyObservedSlopeRejectsOutlierAndProjectsOntoFittedPlane() throws {
        var points:[TechnicalPoint3] = []
        for x in 0..<5 { for z in 0..<5 {
            points.append(.init(x:Double(x),y:1+Double(x)*0.5+(z%2 == 0 ? 0.003 : -0.003),z:Double(z)))
        } }
        points.append(.init(x:2,y:5,z:2))
        let fit = try XCTUnwrap(ObservedPlaneFit.fit(points))
        XCTAssertEqual(fit.inlierCount,25)
        XCTAssertLessThan(fit.maximumResidual,0.01)
        let projected = fit.project(.init(x:2,y:2.01,z:1))
        XCTAssertEqual(projected.y,1+0.5*projected.x,accuracy:0.01)
        XCTAssertEqual(fit.signedDistance(projected),0,accuracy:1e-8)
        XCTAssertEqual(try XCTUnwrap(ObservedPlaneFit.fit(points)).normal,fit.normal)
    }
    func testCollinearAndNonFiniteEvidenceCannotInventSurface() {
        XCTAssertNil(ObservedPlaneFit.fit((0..<10).map { .init(x:Double($0),y:0,z:0) }))
        XCTAssertNil(ObservedPlaneFit.fit([.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:.nan,z:1)]))
    }
}
