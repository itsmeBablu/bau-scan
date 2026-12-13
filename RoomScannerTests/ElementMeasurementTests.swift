import XCTest
@testable import RoomScanner

final class ElementMeasurementTests:XCTestCase {
    private func fixture() -> ElementMeasurement.Document {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let snapshot = ElementReview.Snapshot(id:UUID(),floorID:UUID(),room:room)
        var document = ElementMeasurement.Document(projectID:UUID());document.snapshots = [snapshot]
        document.observations = [.init(snapshotID:snapshot.id,roomID:room.id,elementID:room.walls[0].id,quantity:.wallLength,metres:4,source:.laser,method:ElementMeasurement.Source.laser.method,repeats:[.init(metres:4,source:.laser,method:ElementMeasurement.Source.laser.method)])]
        return document
    }
    func testTypedLaserRoundTripRetainsSnapshotAndUnknownAccuracy() throws {
        let document = fixture(),original = document.snapshots[0].room
        try document.validate()
        let decoded = try JSONDecoder().decode(ElementMeasurement.Document.self,from:JSONEncoder().encode(document))
        XCTAssertEqual(decoded,document);try decoded.validate()
        XCTAssertEqual(decoded.snapshots[0].room,original)
        XCTAssertNil(decoded.observations[0].accuracyMm)
        var bad = document;bad.observations[0].accuracyMm = 1
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].quantity = .openingWidth
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].elementID = UUID()
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].method = "certified"
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.schemaVersion = 2
        XCTAssertThrowsError(try bad.validate())
    }
    func testRepeatMedianAndSpreadAreNotAccuracyAndCannotDiscardEvidence() throws {
        var document = fixture()
        document.observations[0].repeats = [3.99,4,4.02].map { .init(metres:$0,source:.laser,method:ElementMeasurement.Source.laser.method) }
        try document.validate()
        XCTAssertEqual(try XCTUnwrap(document.observations[0].repeatSpread),0.03,accuracy:1e-10)
        XCTAssertNil(document.observations[0].accuracyMm)
        document.observations[0].metres = 4.01
        XCTAssertThrowsError(try document.validate())
    }
    private func hit(_ x:Double) -> ElementMeasurement.Hit {
        .init(position:.init(x:x,y:0,z:0),normal:nil,method:.depth,frameID:UUID(),frameTime:10,ageSeconds:0.1,trackingStable:true)
    }
    func testUnboundTapCannotClaimSavedElementAndRejectsStaleHits() throws {
        var document = ElementMeasurement.Document(projectID:UUID())
        let session = ElementMeasurement.Session(alignment:.unbound)
        document.sessions = [session]
        document.observations = [.init(sessionID:session.id,quantity:.wallLength,metres:2,source:.tap,method:ElementMeasurement.Source.tap.method,repeats:[.init(metres:2,source:.tap,method:ElementMeasurement.Source.tap.method,hits:[hit(0),hit(2)])],unresolvedReason:"Alignment not confirmed")]
        try document.validate()
        var bad = document;bad.observations[0].elementID = UUID()
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].repeats[0].hits[0].ageSeconds = 0.6
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].repeats[0].hits[1].trackingStable = false
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].repeats[0].hits[1].position.x = 2.2
        XCTAssertThrowsError(try bad.validate())
    }
    func testBoundTapRequiresVerifiedRigidPoseAndExactSnapshot() throws {
        var document = fixture()
        let snapshot = document.snapshots[0]
        let points:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:2,y:0,z:0),.init(x:0,y:2,z:0),.init(x:0,y:0,z:2)]
        let matches = points.map { EnvelopeRegistration.Match(survey:$0,architecture:.init(x:$0.x+3,y:$0.y+4,z:$0.z+5)) }
        let fit = try EnvelopeRegistration.solve(matches)
        let session = ElementMeasurement.Session(alignment:.confirmedRigid,snapshotID:snapshot.id,matches:matches,pose:.init(fit),maximumResidual:fit.maximumResidual)
        document.sessions = [session]
        document.observations[0].sessionID = session.id;document.observations[0].source = .tap;document.observations[0].method = ElementMeasurement.Source.tap.method
        document.observations[0].repeats = [.init(metres:4,source:.tap,method:ElementMeasurement.Source.tap.method,hits:[hit(0),hit(4)])]
        try document.validate()
        var bad = document;bad.sessions[0].pose?.columns = []
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.sessions[0].pose?.translation.x += 1
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.sessions[0].snapshotID = UUID()
        XCTAssertThrowsError(try bad.validate())
        bad = document;bad.observations[0].snapshotID = UUID()
        XCTAssertThrowsError(try bad.validate())
    }
}
