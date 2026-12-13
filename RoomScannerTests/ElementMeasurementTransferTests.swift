import XCTest
@testable import RoomScanner

final class ElementMeasurementTransferTests:XCTestCase {
    private func fixture() -> (ProjectLayoutRevision.Floor,ElementMeasurement.Document) {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let reference = ProjectReference(kind:.room,itemID:room.id,library:"icloud")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:nil,house:House(room:room),sources:[reference])
        let snapshot = ElementReview.Snapshot(id:UUID(),floorID:floor.id,room:room)
        var document = ElementMeasurement.Document(projectID:UUID());document.snapshots = [snapshot]
        document.observations = [.init(snapshotID:snapshot.id,roomID:room.id,elementID:room.walls[0].id,sources:[reference],quantity:.wallLength,metres:4,source:.laser,method:ElementMeasurement.Source.laser.method,repeats:[.init(metres:4,source:.laser,method:ElementMeasurement.Source.laser.method)])]
        let session = ElementMeasurement.Session(alignment:.unbound)
        document.sessions = [session]
        let hits:[ElementMeasurement.Hit] = [0.0,2.0].map { .init(position:.init(x:$0,y:0,z:0),normal:nil,method:.depth,frameID:UUID(),frameTime:5,ageSeconds:0.1,trackingStable:true) }
        document.observations.append(.init(sessionID:session.id,quantity:.wallLength,metres:2,source:.tap,method:ElementMeasurement.Source.tap.method,repeats:[.init(metres:2,source:.tap,method:ElementMeasurement.Source.tap.method,hits:hits)],unresolvedReason:"Alignment not confirmed"))
        return (floor,document)
    }
    func testLocalizationPreservesRawEvidenceAndMissingSourcesRemainHistorical() throws {
        let (floor,document) = fixture()
        var reference = floor.sources[0];reference.library = "local"
        let localized = try ElementMeasurementTransfer.localize(document,availableSources:[reference])
        XCTAssertEqual(localized.snapshots,document.snapshots);XCTAssertEqual(localized.sessions,document.sessions)
        XCTAssertEqual(localized.observations[0].repeats,document.observations[0].repeats)
        XCTAssertEqual(localized.observations[1],document.observations[1])
        var localFloor = floor;localFloor.sources = [reference]
        XCTAssertEqual(ElementMeasurement.mapping(localized.observations[0],in:localized,to:localFloor),.exactSavedID)
        let missing = try ElementMeasurementTransfer.localize(document,availableSources:[])
        XCTAssertNotNil(missing.observations[0].unresolvedReason)
        XCTAssertEqual(ElementMeasurement.mapping(missing.observations[0],in:missing,to:localFloor),.historical)
        XCTAssertEqual(missing.observations[0].elementID,document.observations[0].elementID)
        XCTAssertEqual(document.observations[0].sources[0].library,"icloud")
        XCTAssertNil(document.observations[0].unresolvedReason)
    }
    func testHistoricalCloudLocalIdentityCollisionCannotCollapseReferences() throws {
        var (_,document) = fixture()
        var local = document.observations[0].sources[0];local.library = "local"
        document.observations[0].sources.append(local)
        XCTAssertThrowsError(try ElementMeasurementTransfer.localize(document,availableSources:[local]))
    }
    func testConcurrentObservationWriteIsDetected() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let (floor,document) = fixture(),id = document.projectID
        try ElementMeasurementTransfer.verifyUnchanged(nil,root:root,projectID:id)
        let baseline = try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:0,floor:floor,snapshots:document.snapshots,sessions:document.sessions,observations:document.observations)
        XCTAssertThrowsError(try ElementMeasurementTransfer.verifyUnchanged(nil,root:root,projectID:id))
        try ElementMeasurementTransfer.verifyUnchanged(baseline,root:root,projectID:id)
        var next = document.observations[0];next.id = UUID()
        try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:1,floor:floor,observations:[next])
        XCTAssertThrowsError(try ElementMeasurementTransfer.verifyUnchanged(baseline,root:root,projectID:id))
    }
}
