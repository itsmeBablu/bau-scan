import XCTest
@testable import RoomScanner

final class TechnicalDepthAgreementTests:XCTestCase {
    func testMissingDepthCannotBecomeValidatedMeasurement() {
        XCTAssertEqual(TechnicalDepthAgreement.assess(expectedMetres:2,samples:[]),.unavailable)
        XCTAssertEqual(TechnicalDepthAgreement.assess(expectedMetres:2,samples:[.nan,0,2]),.unavailable)
    }
    func testDepthDisagreementAndEdgesRejectPick() {
        XCTAssertEqual(TechnicalDepthAgreement.assess(expectedMetres:2,samples:[1,1.01,1.02]),.inconsistent)
        XCTAssertEqual(TechnicalDepthAgreement.assess(expectedMetres:2,samples:[1.9,2,2.1]),.inconsistent)
        XCTAssertEqual(TechnicalDepthAgreement.assess(expectedMetres:2,samples:[1.99,2,2.01]),.supported)
    }
}
