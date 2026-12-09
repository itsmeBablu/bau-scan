import XCTest
@testable import RoomScanner
final class ArchitecturalEdgeCoverageTests:XCTestCase {
    func testWaitingAndLoopDoNotReplaceMissingEdgeEvidence() {
        let id = UUID();var coverage = ArchitecturalEdgeCoverage()
        for _ in 0..<100 { coverage.observe(id:id,geometryRevision:1,camera:.init(x:0,y:1,z:0),direction:.init(x:0,y:0,z:-1),visibleFraction:1,depthAgreement:true,trackingStable:true) }
        XCTAssertFalse(coverage.supported(id,geometryRevision:1))
        coverage.observe(id:id,geometryRevision:1,camera:.init(x:0.2,y:1,z:0),direction:.init(x:0,y:0,z:-1),visibleFraction:0.5,depthAgreement:true,trackingStable:true)
        XCTAssertFalse(coverage.supported(id,geometryRevision:1))
        coverage.observe(id:id,geometryRevision:1,camera:.init(x:0.2,y:1,z:0),direction:.init(x:0,y:0,z:-1),visibleFraction:1,depthAgreement:true,trackingStable:true)
        XCTAssertTrue(coverage.supported(id,geometryRevision:1))
        XCTAssertFalse(coverage.supported(UUID(),geometryRevision:1))
        XCTAssertFalse(coverage.supported(id,geometryRevision:2))
        coverage.invalidate(id:id,geometryRevision:1)
        XCTAssertFalse(coverage.supported(id,geometryRevision:1))
    }
}

extension ArchitecturalEdgeCoverageTests {
    func testReplacedEdgesAreDiscardedWithoutInventingCoverage() {
        var coverage = ArchitecturalEdgeCoverage()
        let old = UUID(),current = UUID()
        coverage.beginReview(id:old,geometryRevision:1)
        coverage.beginReview(id:current,geometryRevision:1)
        coverage.retain([current])
        XCTAssertNil(coverage.edges[old])
        XCTAssertNotNil(coverage.edges[current])
        XCTAssertFalse(coverage.supported(current,geometryRevision:1))
    }
}

extension ArchitecturalEdgeCoverageTests {
    func testNeighboringSurfaceAndEdgeIndicesNeverShareCoverageIdentity() {
        let base = UUID(uuidString:"00000000-0000-0000-0000-000000000000")!
        let neighbor = UUID(uuidString:"00000000-0000-0000-0000-000000000001")!
        let ids = [base,neighbor].flatMap { surface in (0..<300).map { ArchitecturalEdgeCoverage.identity(surface:surface,index:$0) } }
        XCTAssertEqual(Set(ids).count,600)
        XCTAssertEqual(ArchitecturalEdgeCoverage.identity(surface:base,index:0),ArchitecturalEdgeCoverage.identity(surface:base,index:0))
    }
}
