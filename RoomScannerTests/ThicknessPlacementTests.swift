import XCTest
@testable import RoomScanner

final class ThicknessPlacementTests:XCTestCase {
    func testFrozenLegacySchemaFixtureDecodesWithoutPlacementMetadata() throws {
        let url = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"legacy-layout-v1-no-field-placement",withExtension:"json"))
        let bytes = try Data(contentsOf:url)
        let revision = try JSONDecoder().decode(ProjectLayoutRevision.self,from:bytes)
        try revision.validate()
        XCTAssertEqual(revision.schemaVersion,1)
        XCTAssertNil(revision.floors[0].fieldPlacementCorrections)
        XCTAssertEqual(revision.floors[0].house.allRooms.count,1)
        XCTAssertEqual(Polygon2D.area(revision.floors[0].house.allRooms[0].floorPolygon),12,accuracy:1e-10)
        XCTAssertEqual(try JSONDecoder().decode(ProjectLayoutRevision.self,from:JSONEncoder().encode(revision)),revision)
        XCTAssertEqual(try Data(contentsOf:url),bytes)
    }
    private func floor(registered:Bool = false) -> ProjectLayoutRevision.Floor {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"A")
        var b = a;b.id = UUID();b.name = "B"
        a.floorPolygon = [.init(x:0,y:-3),.init(x:4,y:-3),.init(x:4,y:0),.init(x:0,y:0)]
        b.floorPolygon = [.init(x:0,y:0.24),.init(x:4,y:0.24),.init(x:4,y:3),.init(x:0,y:3)]
        a.transform = .identity;b.transform = .identity
        a.walls = [.init(id:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),height:2.5,thickness:0.1,confidence:.high)]
        b.walls = [.init(id:UUID(),segment:.init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24)),height:2.5,thickness:0.1,confidence:.high)]
        a.openings = [];b.openings = []
        let house = House(name:"House",stories:[.init(index:0,rooms:[a,b])])
        let value = SharedWallMeasurement(roomIDs:[a.id,b.id],wallIDs:[a.walls[0].id,b.walls[0].id],thickness:0.4,source:.manuallyVerified,locked:true)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[.init(kind:.house,itemID:house.id,library:"local")],wallMeasurements:[value])
        if registered {
            let first = ProjectReference(kind:.room,itemID:a.id,library:"icloud"),second = ProjectReference(kind:.room,itemID:b.id,library:"icloud")
            let matches = [Point2D.zero,.init(x:1,y:0),.init(x:0,y:1)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
            floor.sources = [first,second]
            floor.roomRegistrations = [.init(source:second,roomIDs:[b.id],matches:matches,transform:.identity,maximumResidual:0)]
        }
        return floor
    }
    private func proposal(_ floor:ProjectLayoutRevision.Floor) throws -> ThicknessPlacementProposal.Proposal {
        let a = floor.house.allRooms[0],b = floor.house.allRooms[1]
        return try ThicknessPlacementProposal.propose(floor,fixedRoomID:a.id,fixedWallID:a.walls[0].id,movingRoomID:b.id,movingWallID:b.walls[0].id)
    }
    func testFieldPlacementKeepsLocalDimensionsAndClosesThicknessConflict() throws {
        let floor = floor(),preview = try proposal(floor)
        XCTAssertEqual(preview.translation.x,0,accuracy:1e-10)
        XCTAssertEqual(preview.translation.y,0.16,accuracy:1e-10)
        let applied = try ThicknessPlacementProposal.applying(preview,to:floor)
        XCTAssertTrue(WallThicknessReview.issues(applied).isEmpty)
        XCTAssertEqual(applied.house.allRooms.map(\.floorPolygon),floor.house.allRooms.map(\.floorPolygon))
        XCTAssertEqual(applied.house.allRooms.flatMap(\.walls),floor.house.allRooms.flatMap(\.walls))
        XCTAssertEqual(applied.wallMeasurements,floor.wallMeasurements)
        XCTAssertEqual(applied.house.allRooms[0].transform,floor.house.allRooms[0].transform)
        XCTAssertEqual(applied.fieldPlacementCorrections?.count,1)
        XCTAssertNil(applied.fieldPlacementCorrections?.first?.accuracyMm)
        XCTAssertThrowsError(try ThicknessPlacementProposal.applying(preview,to:applied))
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[applied],unresolved:[])
        let ifc = String(decoding:try RevitIFCExporter.export(projectLayout:revision,projectName:"House"),as:UTF8.self)
        XCTAssertTrue(ifc.contains("Bau_FieldPlacement"))
        XCTAssertTrue(ifc.contains(try XCTUnwrap(applied.fieldPlacementCorrections?.first?.id).uuidString))
        XCTAssertTrue(ifc.contains("Field constraint, not independent feature registration"))
    }
    func testRegistrationIsInvalidatedButOwnershipAndTransferProvenanceSurvive() throws {
        let original = floor(registered:true)
        let applied = try ThicknessPlacementProposal.applying(proposal(original),to:original)
        XCTAssertTrue(applied.roomRegistrations?.isEmpty == true)
        XCTAssertEqual(applied.fieldPlacementCorrections?.first?.invalidatedRegistrations,original.roomRegistrations)
        XCTAssertEqual(try JointRoomPlacement.groups(applied).count,2)
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[applied],unresolved:[])
        try revision.validate()
        let local = try ProjectLayoutTransfer.localize(revision)
        XCTAssertEqual(local.floors[0].fieldPlacementCorrections?.first?.invalidatedRegistrations.first?.source.library,"local")
        XCTAssertEqual(original.roomRegistrations?.first?.source.library,"icloud")
    }
    func testLegacyAbsentMetadataRoundTripAndPersistentUndo() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let original = floor(),id = UUID()
        let first = ProjectLayoutRevision(projectID:id,revision:1,floors:[original],unresolved:[])
        let bytes = try JSONEncoder().encode(first)
        XCTAssertFalse(String(decoding:bytes,as:UTF8.self).contains("fieldPlacementCorrections"))
        XCTAssertNil(try JSONDecoder().decode(ProjectLayoutRevision.self,from:bytes).floors[0].fieldPlacementCorrections)
        try ProjectLayoutStore.apply(first,expectedRevision:nil,root:root)
        var second = first;second.revision = 2
        second.floors[0] = try ThicknessPlacementProposal.applying(proposal(original),to:original)
        try ProjectLayoutStore.apply(second,expectedRevision:1,root:root)
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:id)?.current,second)
        XCTAssertThrowsError(try ProjectLayoutStore.apply(second,expectedRevision:1,root:root))
        let undone = try ProjectLayoutStore.undo(root:root,projectID:id,expectedRevision:2)
        XCTAssertEqual(undone.current.floors,[original])
    }
    func testJournalBackupIsRecoveredAndExistingRecoveryCopyIsNeverOverwritten() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let id = UUID(),revision = ProjectLayoutRevision(projectID:id,revision:1,floors:[floor()],unresolved:[])
        try ProjectLayoutStore.apply(revision,expectedRevision:nil,root:root)
        let target = ProjectLayoutStore.url(root:root,projectID:id),backup = PackageReplacement.backup(for:target)
        try FileManager.default.moveItem(at:target,to:backup)
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:id)?.current,revision)
        XCTAssertFalse(FileManager.default.fileExists(atPath:backup.path))
        try FileManager.default.copyItem(at:target,to:backup)
        let saved = try Data(contentsOf:backup)
        var next = revision;next.revision = 2
        XCTAssertThrowsError(try ProjectLayoutStore.apply(next,expectedRevision:1,root:root))
        XCTAssertEqual(try Data(contentsOf:backup),saved)
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:id)?.current,revision)
    }
    func testAttachedEvidenceCompetingLocksAndTamperedProvenanceAreRejected() throws {
        let original = floor()
        var attached = original;attached.envelope = .init(faces:[])
        XCTAssertThrowsError(try proposal(attached))
        var conflict = original
        var value = try XCTUnwrap(original.wallMeasurements?.first);value.thickness = 0.3
        conflict.wallMeasurements?.append(value)
        XCTAssertThrowsError(try proposal(conflict))
        var collision = original,third = original.house.allRooms[1]
        third.id = UUID();third.name = "C"
        third.floorPolygon = [.init(x:0,y:3.05),.init(x:4,y:3.05),.init(x:4,y:4),.init(x:0,y:4)]
        third.walls[0].id = UUID()
        collision.house.stories[0].rooms.append(third)
        XCTAssertThrowsError(try proposal(collision))
        var accepted = try ThicknessPlacementProposal.applying(proposal(original),to:original)
        accepted.fieldPlacementCorrections?[0].accuracyMm = 5
        XCTAssertThrowsError(try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[accepted],unresolved:[]).validate())
        accepted = try ThicknessPlacementProposal.applying(proposal(original),to:original)
        accepted.fieldPlacementCorrections?[0].translation.x += 1
        XCTAssertThrowsError(try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[accepted],unresolved:[]).validate())
    }
}
