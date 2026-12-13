import XCTest
import UniformTypeIdentifiers
@testable import RoomScanner

final class ProjectTransferTests:XCTestCase {
    func testInventoryUsesRelativePathsThroughAnAncestorAlias() throws {
        let fm = FileManager.default,root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:root) }
        let actual = root.appendingPathComponent("actual"),payload = actual.appendingPathComponent("Payload")
        let file = payload.appendingPathComponent("nested/data.txt")
        try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try Data("stable".utf8).write(to:file)
        let alias = root.appendingPathComponent("alias")
        try fm.createSymbolicLink(at:alias,withDestinationURL:actual)
        let canonical = try ProjectTransferPackage.inventory(payload.resolvingSymlinksInPath())
        XCTAssertEqual(canonical.map(\.path),["nested/data.txt"])
        XCTAssertEqual(try ProjectTransferPackage.inventory(alias.appendingPathComponent("Payload")),canonical)
        let link = payload.appendingPathComponent("linked.txt")
        try fm.createSymbolicLink(at:link,withDestinationURL:file)
        XCTAssertThrowsError(try ProjectTransferPackage.inventory(payload))
    }
    private func fixture(_ root:URL) throws -> (RenovationProject,ProjectIndex,[ProjectLibraryEntry],URL) {
        let scan = SyntheticRooms.rectangularRoom().scan
        let plan = FloorPlanBuilder().build(from:scan,name:"Flur")
        let ref = ProjectReference(kind:.room,itemID:plan.id,library:"local")
        var project = RenovationProject(name:"Renovation",references:[ref]); project.notes = "Keep equipment"
        let index = ProjectIndex(projects:[project])
        try ProjectIndexStore.write(index,root:root)
        let url = root.appendingPathComponent(ProjectPayload.path(ref))
        var package = RoomPackage(record:RoomRecord(plan:plan),plan:plan,scan:scan,capturedRoomData:nil,usdzData:nil,thumbnailPNG:nil)
        let photo = SurveyPhoto(id:UUID(),roomID:plan.id,number:1,pose:[1,0,0,0,0,1,0,0,0,0,1,0,2,1.5,3,1],timestamp:1)
        package.surveyPhotos = [photo]; package.surveyPhotoAssets = [photo.id:Data([0xff,0xd8,0xff,0xd9])]
        try package.write(to:url)
        let entry = ProjectLibraryEntry(reference:ref,title:plan.name,date:project.createdAt,area:nil,roomCount:1,root:root,url:url)
        return (project,index,[entry],url)
    }
    func testWholeProjectRoundTripKeepsPackagesAudioAndExportsAndTagsReceipt() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),destination = root.appendingPathComponent("received")
        let (project,index,entries,package) = try fixture(source)
        let ref = try XCTUnwrap(project.references.first)
        var note = ARNote(projectID:project.id,reference:ref,number:1,level:0,roomID:ref.itemID,position:.init(x:1,y:2,z:3),planPosition:nil,language:"de")
        note.text = "Ventil prüfen"; note.audioDuration = 1
        let audio = Data([0,0,0,16])+Data("ftypM4A ".utf8)
        let saved = try ARNoteStore.upsertAudio(note,audio:audio,root:source)
        let export = source.appendingPathComponent("Projects/\(project.id.uuidString)/Exports/Flur.txt")
        try FileManager.default.createDirectory(at:export.deletingLastPathComponent(),withIntermediateDirectories:true)
        try Data("schedule".utf8).write(to:export)
        let file = root.appendingPathComponent("Renovation.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:file)
        XCTAssertEqual(try ProjectTransferPackage.receive(file,root:destination),project.id)
        XCTAssertEqual(try ProjectIndexStore.read(root:destination).projects.first,project)
        XCTAssertEqual(try ARNoteStore.read(root:destination,projectID:project.id).audio[saved.id],audio)
        XCTAssertEqual(try ARNoteStore.index(root:destination,projectID:project.id).notes.first?.position,note.position)
        XCTAssertNotNil(try ProjectReceiptStore.read(root:destination,id:project.id))
        XCTAssertEqual(try ProjectTransferPackage.inventory(package),try ProjectTransferPackage.inventory(destination.appendingPathComponent(ProjectPayload.path(ref))))
        XCTAssertEqual(try Data(contentsOf:destination.appendingPathComponent("Projects/\(project.id.uuidString)/Exports/Flur.txt")),Data("schedule".utf8))
        _ = try ProjectIndexStore.update(root:destination) { $0.projects[0].notes = "Recipient edits" }
        _ = try ProjectTransferPackage.receive(file,root:destination)
        XCTAssertEqual(try ProjectIndexStore.read(root:destination).projects[0].notes,"Recipient edits")
    }
    func testCorruptTransferAndExistingAssetNeverOverwriteRecipient() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,_) = try fixture(source)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        let ref = try XCTUnwrap(project.references.first),existing = recipient.appendingPathComponent(ProjectPayload.path(ref))
        try FileManager.default.createDirectory(at:existing,withIntermediateDirectories:true)
        let sentinel = existing.appendingPathComponent("keep.txt"); try Data("keep".utf8).write(to:sentinel)
        XCTAssertThrowsError(try ProjectTransferPackage.receive(transfer,root:recipient))
        XCTAssertEqual(try Data(contentsOf:sentinel),Data("keep".utf8))
        XCTAssertTrue(try ProjectIndexStore.read(root:recipient).projects.isEmpty)
        let injected = transfer.appendingPathComponent("Payload/extra.txt")
        try Data("tampered".utf8).write(to:injected)
        XCTAssertThrowsError(try ProjectTransferPackage.receive(transfer,root:root.appendingPathComponent("clean")))
    }
    func testMissingAssetFailsAndPathEscapeIsRejected() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let (project,index,_,_) = try fixture(root)
        let target = root.appendingPathComponent("missing.dwalkproject")
        XCTAssertThrowsError(try ProjectTransferPackage.write(projectID:project.id,index:index,entries:[],notesRoot:root,to:target))
        XCTAssertFalse(FileManager.default.fileExists(atPath:target.path))
        for path in ["../escape","/absolute","Projects//empty","C:/escape","folder\\escape"] {
            XCTAssertThrowsError(try ProjectPayload.checked(path,root:root))
        }
        XCTAssertTrue(UTType.dwalkProject.conforms(to:.package))
    }
    func testStudioDesignIncludesSourceAndCloudReferencesBecomeLocal() throws {
        try checkDesignTransfer(conflict: false)
        try checkDesignTransfer(conflict: true)
    }
    private func checkDesignTransfer(conflict: Bool) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (original,_,entries,url) = try fixture(source)
        let plan = try RoomPackage.readPlan(from:url)
        var document = SceneEditDocument.seed(house:House(room:plan),source:.room,id:plan.id,scans:[])
        if conflict {
            document.originalScanID = plan.id
            document.sourceID = UUID()
        }
        let designURL = SceneEditStore.url(root:source,source:.room,id:document.sourceID)
        let saved = try SceneEditStore.write(document,to:designURL)
        let design = ProjectReference(kind:.designRoom,itemID:document.sourceID,library:"icloud")
        var project = original; project.references = [design]
        let index = ProjectIndex(projects:[project]); try ProjectIndexStore.write(index,root:source)
        let remote = ProjectReference(kind:.room,itemID:plan.id,library:"icloud")
        let entry = entries[0]
        let assets = [ProjectLibraryEntry(reference:remote,title:entry.title,date:entry.date,area:nil,roomCount:1,root:source,url:url),
                      ProjectLibraryEntry(reference:design,title:entry.title,date:entry.date,area:nil,roomCount:1,root:source,url:designURL)]
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:assets,notesRoot:source,to:transfer)
        _ = try ProjectTransferPackage.receive(transfer,root:recipient)
        let received = try XCTUnwrap(ProjectIndexStore.read(root:recipient).projects.first)
        XCTAssertEqual(received.references.count,2)
        XCTAssertTrue(received.references.allSatisfy { $0.library == "local" })
        XCTAssertEqual(try SceneEditStore.read(SceneEditStore.url(root:recipient,source:.room,id:document.sourceID),source:.room,id:document.sourceID),saved)
    }
    func testInterruptedImportRollsBackMatchingAssetsAndCanBeRetried() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,_) = try fixture(source)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        let manifest = try JSONDecoder().decode(ProjectTransferPackage.Manifest.self,from:Data(contentsOf:transfer.appendingPathComponent("manifest.json")))
        let stage = recipient.appendingPathComponent(".project-import-"+UUID().uuidString)
        try ProjectPayload.copy(transfer.appendingPathComponent("Payload"),to:stage)
        let owned = stage.appendingPathComponent("Projects/\(project.id.uuidString)")
        try FileManager.default.createDirectory(at:owned,withIntermediateDirectories:true)
        let receipt = ProjectReceiptStore.Receipt(transferID:manifest.id,projectID:project.id,receivedAt:Date())
        try ProjectPayload.encode(receipt).write(to:owned.appendingPathComponent("received.json"))
        let journal = ProjectTransferPackage.ImportJournal(transferID:manifest.id,index:manifest.index,files:try ProjectTransferPackage.inventory(stage))
        try ProjectPayload.encode(journal).write(to:stage.appendingPathComponent(ProjectTransferPackage.journalName))
        let path = ProjectPayload.path(project.references[0]),target = recipient.appendingPathComponent(path)
        try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
        try FileManager.default.moveItem(at:stage.appendingPathComponent(path),to:target)
        XCTAssertEqual(try ProjectTransferPackage.recoverImports(root:recipient),1)
        XCTAssertFalse(FileManager.default.fileExists(atPath:target.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath:stage.path))
        XCTAssertTrue(try ProjectIndexStore.read(root:recipient).projects.isEmpty)
        XCTAssertEqual(try ProjectTransferPackage.receive(transfer,root:recipient),project.id)
    }
    func testInterruptedImportRecoveryRetainsEditedPublishedAsset() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let (project,index,_,package) = try fixture(root.appendingPathComponent("source"))
        let recipient = root.appendingPathComponent("recipient"),stage = recipient.appendingPathComponent(".project-import-"+UUID().uuidString)
        let path = ProjectPayload.path(project.references[0]),target = recipient.appendingPathComponent(path)
        try ProjectPayload.copy(package,to:stage.appendingPathComponent(path))
        let owned = stage.appendingPathComponent("Projects/\(project.id.uuidString)")
        try FileManager.default.createDirectory(at:owned,withIntermediateDirectories:true)
        try Data("fixture".utf8).write(to:owned.appendingPathComponent("receipt.txt"))
        let journal = ProjectTransferPackage.ImportJournal(transferID:UUID(),index:index,files:try ProjectTransferPackage.inventory(stage))
        try ProjectPayload.encode(journal).write(to:stage.appendingPathComponent(ProjectTransferPackage.journalName))
        try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
        try FileManager.default.moveItem(at:stage.appendingPathComponent(path),to:target)
        let edited = target.appendingPathComponent("recipient-edit.txt")
        try Data("keep".utf8).write(to:edited)
        XCTAssertThrowsError(try ProjectTransferPackage.recoverImports(root:recipient))
        XCTAssertEqual(try Data(contentsOf:edited),Data("keep".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath:stage.appendingPathComponent(ProjectTransferPackage.journalName).path))
    }
    func testCommittedImportRecoveryKeepsRecipientEdits() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,_) = try fixture(source)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        _ = try ProjectTransferPackage.receive(transfer,root:recipient)
        let receipt = try XCTUnwrap(ProjectReceiptStore.read(root:recipient,id:project.id))
        let stage = recipient.appendingPathComponent(".project-import-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:stage,withIntermediateDirectories:true)
        let journal = ProjectTransferPackage.ImportJournal(transferID:receipt.transferID,index:index,files:[])
        try ProjectPayload.encode(journal).write(to:stage.appendingPathComponent(ProjectTransferPackage.journalName))
        _ = try ProjectIndexStore.update(root:recipient) { $0.projects[0].notes = "Keep recipient changes" }
        XCTAssertEqual(try ProjectTransferPackage.recoverImports(root:recipient),1)
        XCTAssertFalse(FileManager.default.fileExists(atPath:stage.path))
        XCTAssertEqual(try ProjectIndexStore.read(root:recipient).projects[0].notes,"Keep recipient changes")
    }
    func testWholeProjectCarriesReviewHistoryAndLocalizesOnlyTheStagedCopy() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (original,_,entries,package) = try fixture(source)
        let plan = try RoomPackage.readPlan(from:package)
        var remote = entries[0].reference;remote.library = "icloud"
        var project = original;project.references = [remote]
        let index = ProjectIndex(projects:[project]);try ProjectIndexStore.write(index,root:source)
        let entry = ProjectLibraryEntry(reference:remote,title:plan.name,date:project.createdAt,area:nil,roomCount:1,root:source,url:package)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:plan),sources:[remote])
        try ProjectLayoutStore.apply(.init(projectID:project.id,revision:1,floors:[floor],unresolved:[]),expectedRevision:nil,root:source)
        let reviews = try ElementReviewStore.append(root:source,projectID:project.id,expectedRevision:0,floor:floor,roomID:plan.id,elementID:plan.walls[0].id,status:.needsMeasurement,note:"Check reveal")
        let before = try Data(contentsOf:ElementReviewStore.url(root:source,projectID:project.id)),native = try ProjectTransferPackage.inventory(package)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:[entry],notesRoot:source,to:transfer)
        _ = try ProjectTransferPackage.receive(transfer,root:recipient)
        let received = try ElementReviewStore.read(root:recipient,projectID:project.id)
        let receivedFloor = try XCTUnwrap(ProjectLayoutStore.read(root:recipient,projectID:project.id)?.current.floors.first)
        XCTAssertEqual(received.snapshots,reviews.snapshots)
        XCTAssertEqual(received.events.map(\.id),reviews.events.map(\.id))
        XCTAssertEqual(received.events[0].sources.first?.library,"local")
        XCTAssertEqual(ElementReview.mapping(received.events[0],in:received,to:receivedFloor),.exactSavedID)
        XCTAssertEqual(try Data(contentsOf:ElementReviewStore.url(root:source,projectID:project.id)),before)
        XCTAssertEqual(try ProjectTransferPackage.inventory(package),native)
    }
    func testMalformedReviewCompanionIsRejectedBeforeRecipientPublicationEvenWithValidInventory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,_) = try fixture(source)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        let payload = transfer.appendingPathComponent("Payload"),file = ElementReviewStore.url(root:payload,projectID:project.id)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try Data("{\"schemaVersion\":999}".utf8).write(to:file)
        let manifestURL = transfer.appendingPathComponent("manifest.json")
        let old = try JSONDecoder().decode(ProjectTransferPackage.Manifest.self,from:Data(contentsOf:manifestURL))
        let manifest = ProjectTransferPackage.Manifest(id:old.id,index:old.index,files:try ProjectTransferPackage.inventory(payload))
        try ProjectPayload.encode(manifest).write(to:manifestURL)
        XCTAssertThrowsError(try ProjectTransferPackage.receive(transfer,root:recipient))
        XCTAssertTrue(try ProjectIndexStore.read(root:recipient).projects.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath:recipient.appendingPathComponent(ProjectPayload.path(project.references[0])).path))
    }
}

extension ProjectTransferTests {
    func testMeasurementCompanionTransfersWithoutRewritingSenderOrNativeScan() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,package) = try fixture(source)
        let room = try RoomPackage.readPlan(from:package)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:project.references)
        let snapshot = ElementReview.Snapshot(id:UUID(),floorID:floor.id,room:room)
        let observation = ElementMeasurement.Observation(snapshotID:snapshot.id,roomID:room.id,elementID:room.walls[0].id,sources:floor.sources,quantity:.wallLength,metres:4,source:.laser,method:ElementMeasurement.Source.laser.method,repeats:[.init(metres:4,source:.laser,method:ElementMeasurement.Source.laser.method)])
        let saved = try ElementMeasurementStore.append(root:source,projectID:project.id,expectedRevision:0,floor:floor,snapshots:[snapshot],observations:[observation])
        let corrected = try ElementDimensionOverride.propose(observation,document:saved,floor:floor).adjusted
        try ProjectLayoutStore.apply(.init(projectID:project.id,revision:1,floors:[corrected],unresolved:[]),expectedRevision:nil,root:source)
        let layoutBytes = try Data(contentsOf:ProjectLayoutStore.url(root:source,projectID:project.id))
        let original = try Data(contentsOf:ElementMeasurementStore.url(root:source,projectID:project.id)),scanFiles = try ProjectTransferPackage.inventory(package)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        XCTAssertEqual(try Data(contentsOf:ElementMeasurementStore.url(root:source,projectID:project.id)),original)
        XCTAssertEqual(try ProjectTransferPackage.receive(transfer,root:recipient),project.id)
        XCTAssertEqual(try ElementMeasurementStore.read(root:recipient,projectID:project.id),saved)
        XCTAssertEqual(try Data(contentsOf:ProjectLayoutStore.url(root:source,projectID:project.id)),layoutBytes)
        let receivedLayout = try XCTUnwrap(ProjectLayoutStore.read(root:recipient,projectID:project.id)?.current)
        try ElementDimensionOverride.validateEvidence(receivedLayout,document:saved)
        XCTAssertEqual(try ProjectTransferPackage.inventory(recipient.appendingPathComponent(ProjectPayload.path(project.references[0]))),scanFiles)
        XCTAssertTrue(FileManager.default.fileExists(atPath:recipient.appendingPathComponent("Projects/\(project.id.uuidString)/measurement-compatibility.txt").path))
    }
    func testMalformedMeasurementCompanionWithMatchingInventoryCannotPublishAssets() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = root.appendingPathComponent("source"),recipient = root.appendingPathComponent("recipient")
        let (project,index,entries,_) = try fixture(source)
        let transfer = root.appendingPathComponent("project.dwalkproject")
        try ProjectTransferPackage.write(projectID:project.id,index:index,entries:entries,notesRoot:source,to:transfer)
        let payload = transfer.appendingPathComponent("Payload")
        let file = ElementMeasurementStore.url(root:payload,projectID:project.id)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        var bad = ElementMeasurement.Document(projectID:UUID());bad.schemaVersion = 2
        try JSONEncoder().encode(bad).write(to:file)
        let url = transfer.appendingPathComponent("manifest.json")
        let manifest = try JSONDecoder().decode(ProjectTransferPackage.Manifest.self,from:Data(contentsOf:url))
        let modified = ProjectTransferPackage.Manifest(id:manifest.id,index:manifest.index,files:try ProjectTransferPackage.inventory(payload))
        try ProjectPayload.encode(modified).write(to:url)
        XCTAssertThrowsError(try ProjectTransferPackage.receive(transfer,root:recipient))
        XCTAssertTrue(try ProjectIndexStore.read(root:recipient).projects.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath:recipient.appendingPathComponent(ProjectPayload.path(project.references[0])).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath:ElementMeasurementStore.url(root:recipient,projectID:project.id).path))
    }
}
