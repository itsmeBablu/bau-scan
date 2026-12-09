import XCTest
@testable import RoomScanner

final class ProjectLayoutRevisionTests:XCTestCase {
    func testAtomicHistoryStaleWriteAndPersistentUndo() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let id = UUID()
        let first = ProjectLayoutRevision(projectID:id,revision:1,floors:[],unresolved:["Original"])
        try ProjectLayoutStore.apply(first,expectedRevision:nil,root:root)
        var second = first; second.revision = 2; second.unresolved = ["Adjusted"]
        try ProjectLayoutStore.apply(second,expectedRevision:1,root:root)
        XCTAssertThrowsError(try ProjectLayoutStore.apply(second,expectedRevision:1,root:root))
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:id)?.current,second)
        let undo = try ProjectLayoutStore.undo(root:root,projectID:id,expectedRevision:2)
        XCTAssertEqual(undo.current.unresolved,["Original"])
        XCTAssertEqual(undo.current.revision,3)
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:id),undo)
    }
    func testThicknessRequiresIndependentEvidenceAndRejectsOutlier() {
        let rooms = [UUID(),UUID()],walls = [UUID(),UUID()]
        let result = SharedWallMeasurement.estimate(roomIDs:rooms,wallIDs:walls,separations:[0.239,0.24,0.241,0.8],independentlyRegistered:true)
        XCTAssertEqual(result.thickness ?? 0,0.24,accuracy:0.002)
        XCTAssertEqual(result.source,.estimatedFromBothRooms)
        let assumed = SharedWallMeasurement.estimate(roomIDs:rooms,wallIDs:walls,separations:[0.24,0.24,0.24],independentlyRegistered:false)
        XCTAssertNil(assumed.thickness); XCTAssertEqual(assumed.source,.unknown)
    }
}

extension ProjectLayoutRevisionTests {
    func testInvalidGeometryCannotEnterAcceptedRevision() throws {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.walls[0].thickness = -0.1
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:nil,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        XCTAssertThrowsError(try revision.validate())
    }
}

extension ProjectLayoutRevisionTests {
    func testJournalRejectsSymlinkedProjectDirectory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let outside = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root);try? FileManager.default.removeItem(at:outside) }
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        try FileManager.default.createDirectory(at:outside,withIntermediateDirectories:true)
        try FileManager.default.createSymbolicLink(at:root.appendingPathComponent("Projects"),withDestinationURL:outside)
        let id = UUID(),revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[],unresolved:[])
        XCTAssertThrowsError(try ProjectLayoutStore.read(root:root,projectID:id))
        XCTAssertThrowsError(try ProjectLayoutStore.apply(revision,expectedRevision:nil,root:root))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath:outside.path).isEmpty)
    }
}

extension ProjectLayoutRevisionTests {
    func testFirstAdjustmentPublishesOriginalAndAcceptedAtomically() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let original = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[],unresolved:["Original"])
        var adjusted = original;adjusted.revision = 2;adjusted.unresolved = ["Adjusted"]
        let journal = try ProjectLayoutStore.begin(original:original,adjusted:adjusted,root:root)
        XCTAssertEqual(journal.current,adjusted);XCTAssertEqual(journal.history,[original])
        XCTAssertThrowsError(try ProjectLayoutStore.begin(original:original,adjusted:adjusted,root:root))
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:original.projectID),journal)
        XCTAssertEqual(try ProjectLayoutStore.undo(root:root,projectID:original.projectID,expectedRevision:2).current.unresolved,["Original"])
    }
}

extension ProjectLayoutRevisionTests {
    func testInvalidStairVoidCannotEnterRevision() {
        let feature = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:[.zero,.zero],sourceElementIDs:[])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"First",order:1,elevation:nil,house:House(name:"First",stories:[]),sources:[],architecturalFeatures:[feature])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        XCTAssertThrowsError(try revision.validate())
    }
}
