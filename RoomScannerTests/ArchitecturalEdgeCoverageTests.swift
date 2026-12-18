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

extension ArchitecturalEdgeCoverageTests {
    func testGradualDriftAndChangingSpanRequireFreshEvidence() {
        let edge = ArchitecturalEdgeReference(start: .zero, end: .init(2,0,0), revision: 0)
        XCTAssertFalse(edge.changed(to: .init(0.01,0,0), .init(2.01,0,0)))
        XCTAssertTrue(edge.changed(to: .init(0.06,0,0), .init(2.06,0,0)))
        XCTAssertTrue(edge.changed(to: .init(-0.015,0,0), .init(2.015,0,0)))
    }
}

extension ArchitecturalEdgeCoverageTests {
    func testLongEdgeNeedsTwoViewsOfEverySpanAndRejectsOcclusion() {
        var coverage = ArchitecturalSpanCoverage()
        let edge = UUID()
        func visit(_ x: Float, _ visible: (Float) -> Bool) -> Bool {
            coverage.observe(id: edge, start: .zero, end: .init(3,0,0),
                             camera: .init(x,1,1), stable: true) { visible($0.x) }.supported
        }
        // Both endpoints and midpoint are visible, but a cabinet hides a quarter point.
        XCTAssertFalse(visit(0) { $0 != 0.75 })
        XCTAssertFalse(visit(0.3) { $0 != 0.75 })
        XCTAssertFalse(visit(0) { $0 <= 1.5 })
        XCTAssertFalse(visit(0) { $0 <= 1.5 })
        XCTAssertTrue(visit(0.3) { $0 <= 1.5 })
        XCTAssertTrue(visit(1) { _ in XCTFail("Completed spans need no further depth reads"); return false })
    }

    func testSpanSupportCannotCrossRevisionsRoomsOrRemovedEdges() {
        var coverage = ArchitecturalSpanCoverage()
        let edge = UUID()
        coverage.begin(room: UUID())
        func visit(_ x: Float, _ length: Float, stable: Bool = true) -> (supported: Bool, changed: Bool) {
            coverage.observe(id: edge, start: .zero, end: .init(length,0,0),
                             camera: .init(x,1,1), stable: stable) { _ in
                XCTAssertTrue(stable)
                return true
            }
        }
        XCTAssertFalse(visit(0, 1.5).supported)
        XCTAssertFalse(visit(0.3, 1.5, stable: false).supported)
        XCTAssertTrue(visit(0.3, 1.501).supported)
        let drift = visit(0.6, 1.53)
        XCTAssertTrue(drift.changed)
        XCTAssertFalse(drift.supported)
        XCTAssertTrue(visit(0.9, 1.53).supported)
        coverage.begin(room: UUID())
        XCTAssertFalse(visit(0, 1.53).supported)
        coverage.retain([])
        XCTAssertFalse(visit(0.3, 1.53).supported)
        XCTAssertFalse(visit(0, .nan).supported)
        XCTAssertFalse(visit(0, 1.53).supported)
    }

    func testLongEdgeDepthWorkIsBoundedAndProgressive() {
        var coverage = ArchitecturalSpanCoverage()
        let edge = UUID()
        func visit(_ x: Float, _ visible: ClosedRange<Float>) -> Bool {
            var reads = 0
            let value = coverage.observe(id: edge, start: .zero, end: .init(12,0,0),
                                         camera: .init(x,1,1), stable: true) { p in
                reads += 1
                return visible.contains(p.x)
            }
            XCTAssertLessThanOrEqual(reads, 17)
            return value.supported
        }
        XCTAssertFalse(visit(0, 0...6))
        XCTAssertFalse(visit(1, 0...6))
        XCTAssertFalse(visit(7, 6...12))
        XCTAssertTrue(visit(8, 6...12))
    }
}
