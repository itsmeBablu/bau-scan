import XCTest
@testable import RoomScanner

final class ThicknessEvidenceDiagnosticsTests:XCTestCase {
    func testCrossingFacesCannotKeepOnlyTheConvenientSideAsThicknessEvidence() {
        let (a,original) = faces()
        var b = original
        b.segment = .init(start:.init(x:0,y:-0.02),end:.init(x:4,y:0.02))
        b.inward = b.segment.leftNormal
        let result = SharedWallEstimator.evaluate(a,b)
        XCTAssertEqual(result.reason,.wrongSide)
        XCTAssertNil(result.measurement.thickness)
    }
    private func faces() -> (SharedWallEstimator.Face,SharedWallEstimator.Face) {
        let a = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),inward:.init(x:0,y:-1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        let b = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),inward:.init(x:0,y:1),bottom:0,top:2.5,openings:[],independentlyRegistered:true,registrationResidual:0.01)
        return (a,b)
    }
    func testReasonsSeparateRegistrationGeometryAndOpeningFailures() {
        let (a,b) = faces()
        var changed = b;changed.independentlyRegistered = false
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.notIndependent)
        changed = b;changed.registrationResidual = 0.031
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.registrationResidual)
        changed = b;changed.top = 0.9
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.sharedHeight)
        changed = b;changed.segment.end.y += 1
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.notParallel)
        changed = b;changed.inward = a.inward
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.notOpposing)
        changed = b;changed.segment = .init(start:.init(x:3.9,y:0.24),end:.init(x:5,y:0.24))
        XCTAssertEqual(SharedWallEstimator.evaluate(a,changed).reason,.shortOverlap)
        changed = b;changed.openings = [changed.segment]
        let occluded = SharedWallEstimator.evaluate(a,changed)
        XCTAssertEqual(occluded.reason,.openingOcclusion);XCTAssertNil(occluded.measurement.thickness)
        XCTAssertEqual(occluded.sampleCount,0)
    }
    func testNineSampleStatisticsAreDerivedAndDoNotChangeStoredMeasurementShape() throws {
        let (a,b) = faces(),result = SharedWallEstimator.evaluate(a,b)
        XCTAssertNil(result.reason);XCTAssertEqual(result.sampleCount,9)
        XCTAssertEqual(try XCTUnwrap(result.median),0.24,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(result.medianAbsoluteDeviation),0,accuracy:1e-10)
        XCTAssertEqual(result.measurement,SharedWallEstimator.estimate(a,b))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(result.measurement)) as? [String:Any])
        XCTAssertNil(json["sampleCount"]);XCTAssertNil(json["medianAbsoluteDeviation"])
        var settings = SharedWallEstimator.Settings();settings.maximumRegistrationResidual = 0.005
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b,settings:settings).reason,.registrationResidual)
    }
    func testInvalidSettingsAndNonfiniteGeometryNeverProduceAnEstimate() {
        let (a,b) = faces()
        var settings = SharedWallEstimator.Settings();settings.sampleCount = 0
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b,settings:settings).reason,.invalidGeometry)
        var bad = b;bad.segment.start.x = .nan
        XCTAssertEqual(SharedWallEstimator.evaluate(a,bad).reason,.invalidGeometry)
    }

    func testOpeningCannotHideTaperAtFarEnd() throws {
        var (a,b) = faces()
        a.openings = [.init(start:.init(x:1.5,y:0),end:.init(x:4,y:0))]
        b.segment.end.y += 0.04
        b.inward = b.segment.leftNormal
        let rejected = SharedWallEstimator.evaluate(a,b)
        XCTAssertEqual(rejected.sampleCount,3)
        XCTAssertEqual(rejected.reason,.unstableSamples)
        XCTAssertNil(rejected.measurement.thickness)
        b.segment.end.y -= 0.03
        b.inward = b.segment.leftNormal
        XCTAssertEqual(try XCTUnwrap(SharedWallEstimator.estimate(a,b).spread),0.01,accuracy:0.0001)
    }
}
