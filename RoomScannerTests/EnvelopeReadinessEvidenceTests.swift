import XCTest
@testable import RoomScanner
final class EnvelopeReadinessEvidenceTests:XCTestCase {
    func testMissingEnvelopeNeverPassesEvenWithObservedEdges() {
        var coverage = ArchitecturalEdgeCoverage()
        let id = UUID()
        for x in [0.0,0.2] { coverage.observe(id:id,geometryRevision:1,camera:.init(x:x,y:1,z:0),direction:.init(x:0,y:0,z:-1),visibleFraction:1,depthAgreement:true,trackingStable:true) }
        let evidence = EnvelopeReadinessEvidence.evaluate(envelope:.init(faces:[]),requiredEdges:[.init(id:id,geometryRevision:1,category:.roofWindowEdge,instruction:"Capture the top of the roof window")],coverage:coverage,trackingStable:true,inventoryVerified:true,conflicts:[])
        XCTAssertTrue(evidence.features[0].supported)
        XCTAssertFalse(evidence.boundaryConsistent)
        XCTAssertFalse(RoomReviewReadiness.evaluate(evidence).ready)
    }
}

extension EnvelopeReadinessEvidenceTests {
    func testAtticMissingWindowEdgeThenReadyAndConflict() throws {
        typealias P = TechnicalPoint3
        func p(_ x:Double,_ y:Double,_ z:Double)->P { .init(x:x,y:y,z:z) }
        let a=p(0,0,0),b=p(4,0,0),c=p(4,1,0),d=p(2,3,0),e=p(0,1,0)
        let A=p(0,0,5),B=p(4,0,5),C=p(4,1,5),D=p(2,3,5),E=p(0,1,5)
        func f(_ kind:ArchitecturalEnvelope.Face.Kind,_ points:[P])->ArchitecturalEnvelope.Face { .init(id:UUID(),kind:kind,vertices:points,inferred:false) }
        let envelope = ArchitecturalEnvelope(faces:[f(.wall,[a,b,c,d,e]),f(.wall,[E,D,C,B,A]),f(.floor,[a,A,B,b]),f(.wall,[b,B,C,c]),f(.slope,[c,C,D,d]),f(.slope,[d,D,E,e]),f(.wall,[e,E,A,a])])
        let kinds:[RoomReviewReadiness.Category] = [.wall,.corner,.ceiling,.wallSlopeJunction,.ridge,.roofWindowEdge]
        let edges = kinds.map { EnvelopeReadinessEvidence.RequiredEdge(id:UUID(),geometryRevision:1,category:$0,instruction:$0 == .roofWindowEdge ? "Capture the top of the roof window" : "Capture architectural edge") }
        var coverage = ArchitecturalEdgeCoverage()
        func observe(_ edge:EnvelopeReadinessEvidence.RequiredEdge) {
            for x in [0.0,0.2] { coverage.observe(id:edge.id,geometryRevision:1,camera:p(x,1,0),direction:p(0,0,-1),visibleFraction:1,depthAgreement:true,trackingStable:true) }
        }
        for edge in edges.dropLast() { observe(edge) }
        func status(_ conflicts:Set<UUID> = []) -> RoomReviewReadiness.Status {
            RoomReviewReadiness.evaluate(EnvelopeReadinessEvidence.evaluate(envelope:envelope,requiredEdges:edges,coverage:coverage,trackingStable:true,inventoryVerified:true,conflicts:conflicts))
        }
        XCTAssertFalse(status().ready)
        XCTAssertEqual(status().instruction,"Capture the top of the roof window")
        XCTAssertEqual(status().focusedFeature,edges.last?.id)
        // A loop elsewhere adds no observation to the missing roof-window edge.
        for _ in 0..<20 { observe(edges[0]) }
        XCTAssertFalse(status().ready)
        observe(try XCTUnwrap(edges.last))
        XCTAssertTrue(status().ready);XCTAssertEqual(status().text,"Room ready for review")
        XCTAssertFalse(status([edges[0].id]).ready)
    }
}
