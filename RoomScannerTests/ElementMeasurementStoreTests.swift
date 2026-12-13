import XCTest
@testable import RoomScanner

final class ElementMeasurementStoreTests:XCTestCase {
    private func fixture() -> (ProjectLayoutRevision.Floor,ElementReview.Snapshot,ElementMeasurement.Observation) {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let snapshot = ElementReview.Snapshot(id:UUID(),floorID:floor.id,room:room)
        let observation = ElementMeasurement.Observation(snapshotID:snapshot.id,roomID:room.id,elementID:room.walls[0].id,quantity:.wallLength,metres:4,source:.laser,method:ElementMeasurement.Source.laser.method,repeats:[.init(metres:4,source:.laser,method:ElementMeasurement.Source.laser.method)])
        return (floor,snapshot,observation)
    }
    func testAppendReopenStaleWriterAndChangedSnapshotPreserveHistoryAndGeometry() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let id = UUID(),(floor,snapshot,observation) = fixture()
        XCTAssertEqual(try ElementMeasurementStore.read(root:root,projectID:id),.init(projectID:id))
        let saved = try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:0,floor:floor,snapshots:[snapshot],observations:[observation])
        XCTAssertEqual(try ElementMeasurementStore.read(root:root,projectID:id),saved)
        XCTAssertFalse(FileManager.default.fileExists(atPath:ProjectLayoutStore.url(root:root,projectID:id).path))
        let file = ElementMeasurementStore.url(root:root,projectID:id),bytes = try Data(contentsOf:file)
        var next = observation;next.id = UUID()
        XCTAssertThrowsError(try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:0,floor:floor,observations:[next]))
        XCTAssertThrowsError(try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:1,floor:floor,observations:[observation]))
        var changed = floor;changed.house.stories[0].rooms[0].walls[0].segment.end.x += 0.1
        XCTAssertThrowsError(try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:1,floor:changed,observations:[next]))
        XCTAssertEqual(try Data(contentsOf:file),bytes)
        XCTAssertEqual(saved.snapshots[0].room,floor.house.allRooms[0])
    }
    func testBackupRecoveryUnsupportedVersionAndCorruptionDoNotLoseEvidence() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let id = UUID(),(floor,snapshot,observation) = fixture()
        let saved = try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:0,floor:floor,snapshots:[snapshot],observations:[observation])
        let file = ElementMeasurementStore.url(root:root,projectID:id),backup = PackageReplacement.backup(for:file)
        try FileManager.default.moveItem(at:file,to:backup)
        XCTAssertEqual(try ElementMeasurementStore.read(root:root,projectID:id),saved)
        for bytes in [Data("broken".utf8),try JSONEncoder().encode({var bad = saved;bad.schemaVersion = 2;return bad}())] {
            try bytes.write(to:file)
            XCTAssertThrowsError(try ElementMeasurementStore.read(root:root,projectID:id))
            XCTAssertThrowsError(try ElementMeasurementStore.append(root:root,projectID:id,expectedRevision:1,floor:floor,observations:[observation]))
            XCTAssertEqual(try Data(contentsOf:file),bytes)
        }
    }
}
