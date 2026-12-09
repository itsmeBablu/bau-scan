import XCTest
@testable import RoomScanner
final class CaptureReviewEvidenceStoreTests:XCTestCase {
    func testMissingEdgePersistsAcrossReopenWithoutChangingCapture() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let original = Data("original capture evidence".utf8)
        let capture = root.appendingPathComponent("room.json")
        try original.write(to:capture)
        let feature = RoomReviewReadiness.Feature(id:UUID(),category:.roofWindowEdge,supported:false,conflict:false,instruction:"Capture the top of the roof window")
        let evidence = RoomReviewReadiness.Evidence(trackingStable:true,boundaryConsistent:true,architecturalInventoryComplete:true,features:[feature])
        try CaptureReviewEvidenceStore.write(evidence,in:root)
        XCTAssertEqual(try CaptureReviewEvidenceStore.read(in:root),evidence)
        XCTAssertEqual(try Data(contentsOf:capture),original)
        XCTAssertFalse(RoomReviewReadiness.evaluate(try XCTUnwrap(CaptureReviewEvidenceStore.read(in:root))).ready)
    }
}
