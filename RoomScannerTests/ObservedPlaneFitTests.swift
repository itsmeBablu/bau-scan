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
    func testWeightedFitReducesKnownSyntheticBiasWithoutRelaxingOutlierGate() throws {
        var points:[TechnicalPoint3] = [],weights:[Double] = []
        for x in 0..<5 { for z in 0..<5 {
            // Same spatial support from two simulated observations. One has a
            // known 20 mm bias and low relative weight; this is not field data.
            let px = Double(x),pz = Double(z)
            points.append(.init(x:px,y:1+px*0.5,z:pz));weights.append(1)
            points.append(.init(x:px,y:1+px*0.5+0.02,z:pz));weights.append(0.01)
        } }
        points.append(.init(x:2,y:8,z:2));weights.append(1)
        let baseline = try XCTUnwrap(ObservedPlaneFit.fit(points))
        let refined = try XCTUnwrap(ObservedPlaneFit.fit(points,weights:weights))
        let truth = TechnicalPoint3(x:2,y:2,z:2)
        print("Synthetic plane distance only: baseline=\(abs(baseline.signedDistance(truth))) weighted=\(abs(refined.signedDistance(truth))) metres; not physical accuracy")
        XCTAssertLessThan(abs(refined.signedDistance(truth)),abs(baseline.signedDistance(truth))*0.1)
        XCTAssertEqual(refined.inlierCount,50)
        XCTAssertLessThan(refined.maximumResidual,0.03)
        XCTAssertEqual(try XCTUnwrap(ObservedPlaneFit.fit(points,weights:weights)).normal,refined.normal)
        // Uniform weights reproduce the existing unweighted path.
        let uniform = try XCTUnwrap(ObservedPlaneFit.fit(points,weights:Array(repeating:1,count:points.count)))
        XCTAssertEqual(uniform.origin,baseline.origin);XCTAssertEqual(uniform.normal,baseline.normal)
    }
    func testInvalidWeightsAndConcentratedCollinearSupportCannotInventPlane() {
        let points:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:0,z:1)]
        for weights in [[1,1],[1,1,0],[1,1,Double.nan],[1,1,2]] {
            XCTAssertNil(ObservedPlaneFit.fit(points,weights:weights))
        }
        XCTAssertNil(ObservedPlaneFit.fit((0..<10).map {.init(x:Double($0),y:0,z:0)},weights:Array(repeating:1,count:10)))
        XCTAssertNil(ObservedPlaneFit.fit(Array(repeating:points[0],count:4001)))
    }
}
