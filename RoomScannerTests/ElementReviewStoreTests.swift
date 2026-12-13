import XCTest
@testable import RoomScanner

final class ElementReviewStoreTests:XCTestCase {
    func testMalformedSnapshotGeometryRejectsReadTransferAndAppendWithoutReplacingBytes() throws {
        let directory = root();defer { try? FileManager.default.removeItem(at:directory) }
        let id = UUID(),value = floor(),valid = try append(value,directory,id)
        var malformed = valid
        malformed.snapshots[0].room.walls[0].segment.end.x = 1e200
        XCTAssertThrowsError(try malformed.validate())
        XCTAssertThrowsError(try ElementReviewTransfer.localize(malformed,availableSources:[]))
        let bytes = try JSONEncoder().encode(malformed),file = ElementReviewStore.url(root:directory,projectID:id)
        try bytes.write(to:file)
        XCTAssertThrowsError(try ElementReviewStore.read(root:directory,projectID:id))
        XCTAssertThrowsError(try append(value,directory,id,revision:1))
        XCTAssertEqual(try Data(contentsOf:file),bytes)
        malformed = valid;malformed.snapshots[0].room.transform.translation.y = .nan
        XCTAssertThrowsError(try malformed.validate())
        malformed = valid;malformed.snapshots[0].room.openings[0].height = .infinity
        XCTAssertThrowsError(try malformed.validate())
        malformed = valid;malformed.snapshots[0].room.objects[0].size.depth = 1e200
        XCTAssertThrowsError(try malformed.validate())
        malformed = valid;malformed.events[0].unresolvedSourceIDs = [id,id]
        XCTAssertThrowsError(try malformed.validate())
        XCTAssertNoThrow(try valid.validate())
    }
    private func floor() -> ProjectLayoutRevision.Floor {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        return .init(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
    }
    private func root() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    @discardableResult
    private func append(_ floor:ProjectLayoutRevision.Floor,_ root:URL,_ id:UUID,revision:Int = 0) throws -> ElementReview.Document {
        try ElementReviewStore.append(root:root,projectID:id,expectedRevision:revision,floor:floor,roomID:floor.house.allRooms[0].id,elementID:floor.house.allRooms[0].walls[0].id,status:.needsMeasurement,note:"Recheck with laser")
    }
    func testAbsentFileAndNotesRoundTripDoNotWriteSourceOrLayout() throws {
        let directory = root();defer { try? FileManager.default.removeItem(at:directory) }
        let id = UUID(),value = floor(),original = value
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),.init(projectID:id))
        let first = try append(value,directory,id)
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),first)
        XCTAssertEqual(value,original)
        XCTAssertFalse(FileManager.default.fileExists(atPath:ProjectLayoutStore.url(root:directory,projectID:id).path))
        XCTAssertNil(first.events[0].accuracyMm)
        XCTAssertEqual(ElementReview.mapping(first.events[0],in:first,to:value),.exactSavedID)
        let second = try append(value,directory,id,revision:1)
        XCTAssertEqual(second.snapshots.count,1);XCTAssertEqual(second.events.count,2)
        XCTAssertEqual(second.events[0],first.events[0])
    }
    func testStaleWriteAndExistingBackupKeepBothOriginalVersions() throws {
        let directory = root();defer { try? FileManager.default.removeItem(at:directory) }
        let id = UUID(),value = floor()
        let first = try append(value,directory,id)
        XCTAssertThrowsError(try append(value,directory,id))
        let file = ElementReviewStore.url(root:directory,projectID:id),backup = PackageReplacement.backup(for:file)
        try FileManager.default.copyItem(at:file,to:backup)
        let bytes = try Data(contentsOf:backup)
        XCTAssertThrowsError(try append(value,directory,id,revision:1))
        XCTAssertEqual(try Data(contentsOf:file),bytes);XCTAssertEqual(try Data(contentsOf:backup),bytes)
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),first)
    }
    func testBackupOnlyRecoversAndCorruptOrUnknownVersionIsNeverOverwritten() throws {
        let directory = root();defer { try? FileManager.default.removeItem(at:directory) }
        let id = UUID(),value = floor(),first = try append(value,directory,id)
        let file = ElementReviewStore.url(root:directory,projectID:id),backup = PackageReplacement.backup(for:file)
        try FileManager.default.moveItem(at:file,to:backup)
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),first)
        var bad = first;bad.schemaVersion = 2
        let bytes = try JSONEncoder().encode(bad);try bytes.write(to:file)
        XCTAssertThrowsError(try ElementReviewStore.read(root:directory,projectID:id))
        XCTAssertThrowsError(try append(value,directory,id,revision:1))
        XCTAssertEqual(try Data(contentsOf:file),bytes)
        let corrupt = Data("not json".utf8);try corrupt.write(to:file)
        XCTAssertThrowsError(try append(value,directory,id,revision:1))
        XCTAssertEqual(try Data(contentsOf:file),corrupt)
    }
    func testChangedGeometryDuplicateIDsAndUnresolvedLiveIDsNeverRemapByName() throws {
        let value = floor(),document = try ElementReview.appending(to:.init(projectID:UUID()),floor:value,roomID:value.house.allRooms[0].id,elementID:value.house.allRooms[0].walls[0].id,status:.noted,note:"")
        var changed = value
        changed.house.stories[0].rooms[0].walls[0].segment.end.x += 0.1
        XCTAssertEqual(ElementReview.mapping(document.events[0],in:document,to:changed),.unresolved)
        changed = value;changed.house.stories[0].rooms.append(value.house.allRooms[0])
        XCTAssertEqual(ElementReview.mapping(document.events[0],in:document,to:changed),.unresolved)
        var unresolved = document;unresolved.events[0].unresolvedSourceIDs = [UUID()]
        XCTAssertEqual(ElementReview.mapping(unresolved.events[0],in:unresolved,to:value),.unresolved)
        var invalid = document;invalid.events[0].elementID = UUID()
        XCTAssertThrowsError(try invalid.validate())
        invalid = document;invalid.events[0].accuracyMm = 1
        XCTAssertThrowsError(try invalid.validate())
        XCTAssertEqual(ElementReview.mapping(document.events[0],in:document,to:value),.exactSavedID)
    }
    func testExplicitNoteLinksRoundTripAndCannotLinkUnknownDuplicateOrOtherSourceNotes() throws {
        let directory = root();defer { try? FileManager.default.removeItem(at:directory) }
        let id = UUID();var value = floor()
        let room = value.house.allRooms[0],reference = ProjectReference(kind:.room,itemID:room.id,library:"local")
        value.sources = [reference]
        var note = ARNote(projectID:id,reference:reference,number:1,level:0,roomID:room.id,position:nil,planPosition:nil,language:"en")
        note.text = "Laser reference in notebook"
        let saved = try ARNoteStore.upsertText(note,root:directory)
        let result = try ElementReviewStore.append(root:directory,projectID:id,expectedRevision:0,floor:value,roomID:room.id,elementID:room.walls[0].id,status:.noted,note:"Context only",noteIDs:[saved.id])
        XCTAssertEqual(result.events[0].noteIDs,[saved.id])
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),result)
        XCTAssertEqual(try ARNoteStore.index(root:directory,projectID:id).notes.first?.text,saved.text)
        XCTAssertNil(result.events[0].accuracyMm)
        for ids in [[UUID()],[saved.id,saved.id]] {
            XCTAssertThrowsError(try ElementReviewStore.append(root:directory,projectID:id,expectedRevision:1,floor:value,roomID:room.id,elementID:nil,status:.noted,note:"",noteIDs:ids))
        }
        value.sources = [.init(kind:.room,itemID:UUID(),library:"local")]
        XCTAssertThrowsError(try ElementReviewStore.append(root:directory,projectID:id,expectedRevision:1,floor:value,roomID:room.id,elementID:nil,status:.noted,note:"",noteIDs:[saved.id]))
        XCTAssertEqual(try ElementReviewStore.read(root:directory,projectID:id),result)
    }
}
