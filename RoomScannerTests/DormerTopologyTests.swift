import XCTest
@testable import RoomScanner

final class DormerTopologyTests:XCTestCase {
    func testObservedCheeksCapAndMainSlopeSupportDormerWithoutFillingMissingFace() throws {
        typealias P = TechnicalPoint3
        let front = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[P(x:0,y:1,z:0),P(x:2,y:1,z:0),P(x:2,y:3,z:0),P(x:0,y:3,z:0)],inferred:false)
        let left = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[P(x:0,y:1,z:0),P(x:0,y:3,z:0),P(x:0,y:3,z:2)],inferred:false)
        let right = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[P(x:2,y:1,z:0),P(x:2,y:3,z:2),P(x:2,y:3,z:0)],inferred:false)
        let cap = ArchitecturalEnvelope.Face(id:UUID(),kind:.ceiling,vertices:[P(x:0,y:3,z:0),P(x:2,y:3,z:0),P(x:2,y:3,z:2),P(x:0,y:3,z:2)],inferred:false)
        let roof = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[P(x:-1,y:1,z:0),P(x:0,y:1,z:0),P(x:0,y:3,z:2),P(x:2,y:3,z:2),P(x:2,y:1,z:0),P(x:3,y:1,z:0),P(x:3,y:4,z:3),P(x:-1,y:4,z:3)],inferred:false)
        let floor = ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:[P(x:-1,y:0,z:0),P(x:3,y:0,z:0),P(x:3,y:0,z:3),P(x:-1,y:0,z:3)],inferred:false)
        let window = ArchitecturalEnvelope.Face(id:UUID(),kind:.window,vertices:[P(x:0.5,y:1.5,z:0),P(x:1.5,y:1.5,z:0),P(x:1.5,y:2.5,z:0),P(x:0.5,y:2.5,z:0)],inferred:false)
        let faces = [front,left,right,cap,roof,floor]
        let proposal = try XCTUnwrap(DormerTopology.proposals(envelope:.init(faces:faces),windows:[window]).first)
        XCTAssertEqual(proposal.frontFaceID,front.id)
        XCTAssertEqual(Set(proposal.cheekFaceIDs),Set([left.id,right.id]))
        XCTAssertEqual(proposal.capFaceID,cap.id)
        XCTAssertEqual(proposal.mainSlopeFaceIDs,[roof.id])
        XCTAssertTrue(DormerTopology.proposals(envelope:.init(faces:faces.filter{$0.id != left.id}),windows:[window]).isEmpty)
    }
    func testOrdinaryWallWindowIsNotPromotedToDormerAndVerticalProposalIsOptIn() throws {
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:3,z:0),.init(x:0,y:3,z:0)],inferred:false)
        let floor = ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:0,z:4),.init(x:0,y:0,z:4)],inferred:false)
        let window = ArchitecturalEnvelope.Face(id:UUID(),kind:.window,vertices:[.init(x:1,y:1,z:0),.init(x:2,y:1,z:0),.init(x:2,y:2,z:0),.init(x:1,y:2,z:0)],inferred:false)
        let envelope = ArchitecturalEnvelope(faces:[floor,host])
        XCTAssertTrue(InclinedOpening.proposals(observations:[window],envelope:envelope).isEmpty)
        XCTAssertEqual(InclinedOpening.proposals(observations:[window],envelope:envelope,includeVerticalHosts:true).count,1)
        XCTAssertTrue(DormerTopology.proposals(envelope:envelope,windows:[window]).isEmpty)
        XCTAssertTrue(DormerTopology.proposals(envelope:.init(faces:[]),windows:[window]).isEmpty)
    }
}
