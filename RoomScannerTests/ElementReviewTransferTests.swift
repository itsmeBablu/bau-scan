import XCTest
@testable import RoomScanner

final class ElementReviewTransferTests:XCTestCase {
    private func fixture() throws -> (ProjectLayoutRevision.Floor,ElementReview.Document) {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[.init(kind:.room,itemID:room.id,library:"icloud")])
        let document = try ElementReview.appending(to:.init(projectID:UUID()),floor:floor,roomID:room.id,elementID:room.walls[0].id,status:.noted,note:"Keep history")
        return (floor,document)
    }
    func testLocalizesStagedSourcesWithoutChangingSnapshotIDsOrSenderAndFlagsMissingSources() throws {
        let (floor,document) = try fixture(),original = document
        var local = floor.sources[0];local.library = "local"
        let result = try ElementReviewTransfer.localize(document,availableSources:[local])
        XCTAssertEqual(result.snapshots,document.snapshots)
        XCTAssertEqual(result.events.map(\.id),document.events.map(\.id))
        XCTAssertEqual(result.events[0].sources,[local])
        XCTAssertTrue(result.events[0].unresolvedSourceIDs.isEmpty)
        XCTAssertEqual(document,original)
        let missing = try ElementReviewTransfer.localize(document,availableSources:[])
        XCTAssertEqual(missing.events[0].unresolvedSourceIDs,[local.itemID])
        var localFloor = floor;localFloor.sources = [local]
        XCTAssertEqual(ElementReview.mapping(result.events[0],in:result,to:localFloor),.exactSavedID)
        XCTAssertEqual(ElementReview.mapping(missing.events[0],in:missing,to:localFloor),.unresolved)
    }
    func testHistoricalCloudLocalCollisionRejectsRatherThanCombiningSourceIdentity() throws {
        var (_,document) = try fixture()
        var local = document.events[0].sources[0];local.library = "local"
        document.events[0].sources.append(local)
        XCTAssertThrowsError(try ElementReviewTransfer.localize(document,availableSources:[local]))
    }
    func testNewConcurrentReviewInvalidatesTransferBaseline() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let (floor,document) = try fixture(),id = document.projectID
        try ElementReviewTransfer.verifyUnchanged(nil,root:root,projectID:id)
        let saved = try ElementReviewStore.append(root:root,projectID:id,expectedRevision:0,floor:floor,roomID:floor.house.allRooms[0].id,elementID:nil,status:.noted,note:"First")
        XCTAssertThrowsError(try ElementReviewTransfer.verifyUnchanged(nil,root:root,projectID:id))
        try ElementReviewTransfer.verifyUnchanged(saved,root:root,projectID:id)
        try ElementReviewStore.append(root:root,projectID:id,expectedRevision:1,floor:floor,roomID:floor.house.allRooms[0].id,elementID:nil,status:.noted,note:"Second")
        XCTAssertThrowsError(try ElementReviewTransfer.verifyUnchanged(saved,root:root,projectID:id))
    }
}
