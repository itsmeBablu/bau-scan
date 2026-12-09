import XCTest
@testable import RoomScanner
final class RoomReviewReadinessTests:XCTestCase {
    func testMissingRoofWindowEdgePreventsReadyAndConflictReverts() {
        let categories:[RoomReviewReadiness.Category] = [.wall,.corner,.ceiling,.wallSlopeJunction,.ridge,.roofWindowEdge]
        var evidence = RoomReviewReadiness.Evidence(trackingStable:true,boundaryConsistent:true,architecturalInventoryComplete:true,features:categories.map { .init(id:UUID(),category:$0,supported:true,conflict:false,instruction:"Capture the top of the roof window") })
        evidence.features[5].supported = false
        XCTAssertFalse(RoomReviewReadiness.evaluate(evidence).ready)
        XCTAssertEqual(RoomReviewReadiness.evaluate(evidence).focusedFeature,evidence.features[5].id)
        evidence.features[5].supported = true
        XCTAssertTrue(RoomReviewReadiness.evaluate(evidence).ready)
        evidence.features[0].conflict = true
        XCTAssertFalse(RoomReviewReadiness.evaluate(evidence).ready)
        evidence.features[0].conflict = false; evidence.architecturalInventoryComplete = false
        XCTAssertFalse(RoomReviewReadiness.evaluate(evidence).ready)
    }
}
