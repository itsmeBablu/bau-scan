import XCTest
import UniformTypeIdentifiers
import CryptoKit
@testable import RoomScanner

/// Paquet `.housescan` (v2 phase 2) : écriture/lecture, pièces imbriquées, bibliothèque, import, exports.
@MainActor
final class HousePackageTests: XCTestCase {
    var location: StorageLocation!
    var store: RoomStore!

    override func setUp() async throws {
        location = .temporary()
        store = RoomStore(location: location)
        store.reload()
    }
    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: location.documentsURL)
    }

    /// Two-level house built from synthetic structure, with room packages.
    private func housePackage(name: String = "Maison", createdAt: Date = Date()) -> HousePackage {
        let structure = SyntheticRooms.twoStoryHouse()
        let house = try! HouseBuilder().build(from: structure, name: name)
        let rooms = house.allRooms.map { plan in RoomPackage(record: RoomRecord(plan: plan, createdAt: createdAt), plan: plan, scan: structure.rooms.first { $0.id == plan.id }) }
        return HousePackage(record: HouseRecord(house: house, createdAt: createdAt), house: house, structure: structure, capturedStructureData: Data("apple".utf8),
                            rooms: rooms, usdzData: Data([0, 1, 2]), thumbnailPNG: PlanRenderer.thumbnailPNG(for: house))
    }

    func testWriteReadRoundTrip() throws {
        let pkg = housePackage()
        let url = location.housePackageURL(for: pkg.record.id)
        try pkg.write(to: url)
        XCTAssertEqual(url.pathExtension, "housescan")
        XCTAssertEqual(try HousePackage.readRecord(from: url), pkg.record)
        XCTAssertEqual(try HousePackage.readHouse(from: url), pkg.house)
        XCTAssertEqual(try HousePackage.readStructure(from: url), pkg.structure)
        XCTAssertEqual(HousePackage.roomPackageURLs(in: url).count, pkg.rooms.count, "une pièce imbriquée par plan")
        for roomURL in HousePackage.roomPackageURLs(in: url) {
            XCTAssertEqual(roomURL.pathExtension, "roomscan")
            let room = try RoomPackage.read(from: roomURL)
            XCTAssertTrue(pkg.house.allRooms.contains(room.plan))
        }
        XCTAssertNotNil(HousePackage.usdzURL(in: url)); XCTAssertNotNil(HousePackage.thumbnailURL(in: url))
        XCTAssertEqual(try Data(contentsOf: url.appendingPathComponent(FileLayout.HousePackageFile.capturedStructure)), Data("apple".utf8))
    }

    @MainActor func testHouseRoomRenamePersistsThroughRebuildWithoutChangingRawStructure() throws {
        let location = StorageLocation.temporary(),package = housePackage()
        let store = RoomStore(location: location,allowsCloud: false)
        let record = try store.saveHouse(package),url = store.packageURL(for: record)
        let raw = try HousePackage.readStructure(from: url)
        let room = try XCTUnwrap(package.house.allRooms.first)
        try store.renameRoom(in: record,roomID: room.id,to: "  Plant room  ")
        XCTAssertEqual(try store.house(for: record).allRooms.first { $0.id == room.id }?.name,"Plant room")
        XCTAssertEqual(try HousePackage.readStructure(from: url),raw)
        XCTAssertThrowsError(try store.renameRoom(in: record,roomID: room.id,to: "  "))
        XCTAssertEqual(try store.house(for: record).allRooms.first { $0.id == room.id }?.name,"Plant room")
    }
    func testRecordSummarisesHouse() {
        let pkg = housePackage()
        XCTAssertEqual(pkg.record.roomCount, pkg.house.allRooms.count)
        XCTAssertEqual(pkg.record.storyCount, 2)
        XCTAssertEqual(pkg.record.areaM2, HouseMeasurements(house: pkg.house).floorArea, accuracy: 1e-6)
        XCTAssertEqual(pkg.record.id, pkg.house.id)
    }

    func testStoreListsSavesRenamesDeletes() throws {
        XCTAssertTrue(store.houseRecords.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: location.housesURL.path))
        let older = housePackage(name: "Ancienne", createdAt: Date(timeIntervalSinceNow: -3600))
        let newer = housePackage(name: "Récente")
        try store.saveHouse(older); try store.saveHouse(newer)
        XCTAssertEqual(store.houseRecords.map(\.name), ["Récente", "Ancienne"], "du plus récent au plus ancien")
        let fresh = RoomStore(location: location); fresh.reload()
        XCTAssertEqual(fresh.houseRecords.map(\.name), ["Récente", "Ancienne"])
        XCTAssertTrue(fresh.records.isEmpty, "les pièces imbriquées n'apparaissent pas comme pièces libres")

        try store.rename(older.record, to: "  Chalet ")
        XCTAssertEqual(store.houseRecords.last?.name, "Chalet")
        XCTAssertEqual(try HousePackage.readHouse(from: store.packageURL(for: older.record)).name, "Chalet")
        XCTAssertEqual(try store.house(for: store.houseRecords.last!).name, "Chalet")

        try store.delete(LibraryItem.house(newer.record))
        XCTAssertEqual(store.houseRecords.map(\.name), ["Chalet"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.packageURL(for: newer.record).path))
        XCTAssertEqual(store.proposedHouseName(), String(localized: "house.defaultName"))
    }

    func testHouseIsRebuiltFromStructureKeepingRoomNames() throws {
        var pkg = housePackage()
        // Stored `house.json` is intentionally obsolete (custom names, empty plan).
        pkg.house.stories[0].rooms[0].name = "Séjour"
        var stale = pkg.house; stale.stories[0].rooms[0].walls = []
        pkg.house = stale
        pkg.record = HouseRecord(house: stale, createdAt: pkg.record.createdAt)
        try store.saveHouse(pkg)
        let rebuilt = try store.house(for: pkg.record)
        XCTAssertFalse(rebuilt.stories[0].rooms[0].walls.isEmpty, "recalculé depuis structure.json")
        XCTAssertEqual(rebuilt.stories[0].rooms[0].name, "Séjour", "nom conservé")
        XCTAssertEqual(try HousePackage.readHouse(from: store.packageURL(for: pkg.record)), rebuilt, "paquet rafraîchi")
        XCTAssertEqual(store.houseRecords.first?.roomCount, rebuilt.allRooms.count)
    }

    /// Schema version bump: house saved before v2 phase 5 has names
    /// derived from first section only, and area summing individual rooms.
    /// On reload, both are recalculated and package rewritten - ensuring
    /// fix is visible on already scanned house without rescanning.
    func testSchemaMigrationRecomputesAutomaticNamesAndArea() throws {
        var pkg = housePackage()
        pkg.house.stories[0].rooms[0].name = "Ancien nom automatique"
        pkg.record = HouseRecord(house: pkg.house, createdAt: pkg.record.createdAt)
        pkg.record.schemaVersion = 1
        pkg.record.areaM2 = 999
        try store.saveHouse(pkg)

        let rebuilt = try store.house(for: pkg.record)
        XCTAssertNotEqual(rebuilt.stories[0].rooms[0].name, "Ancien nom automatique", "noms automatiques recalculés à la montée de schéma")
        let record = try XCTUnwrap(store.houseRecords.first { $0.id == pkg.record.id })
        XCTAssertEqual(record.schemaVersion, FloorPlan.schemaVersion, "le paquet adopte le schéma courant")
        XCTAssertEqual(record.areaM2, HouseMeasurements(house: rebuilt).floorArea, accuracy: 1e-9)
        XCTAssertNotEqual(record.areaM2, 999, "la surface stockée est rafraîchie")
        XCTAssertEqual(try HousePackage.readRecord(from: store.packageURL(for: pkg.record)), record, "meta.json réécrit")
    }

    /// Library must display corrected area without opening the house:
    /// `reload()` migrates packages from previous schema.
    func testReloadMigratesStaleSchemaSoTheLibraryShowsTheCorrectedArea() throws {
        var pkg = housePackage()
        pkg.record.schemaVersion = 1
        pkg.record.areaM2 = 999
        try store.saveHouse(pkg)

        let fresh = RoomStore(location: location)
        fresh.reload()
        let record = try XCTUnwrap(fresh.houseRecords.first { $0.id == pkg.record.id })
        XCTAssertEqual(record.schemaVersion, FloorPlan.schemaVersion)
        XCTAssertNotEqual(record.areaM2, 999, "surface recalculée dès le chargement de la bibliothèque")
        XCTAssertEqual(record.areaM2, HouseMeasurements(house: try fresh.house(for: record)).floorArea, accuracy: 1e-9)
    }

    func testImportDuplicateGetsNewIdentity() throws {
        let pkg = housePackage()
        try store.saveHouse(pkg)
        let external = FileManager.default.temporaryDirectory.appendingPathComponent("ext-\(UUID().uuidString).housescan")
        defer { try? FileManager.default.removeItem(at: external) }
        try pkg.write(to: external)
        let imported = try store.importAny(from: external)
        guard case .house(let record) = imported else { return XCTFail("un .housescan importe une maison") }
        XCTAssertNotEqual(record.id, pkg.record.id)
        XCTAssertTrue(record.name.hasPrefix("Maison"))
        XCTAssertEqual(store.houseRecords.count, 2)
        let house = try HousePackage.readHouse(from: store.packageURL(for: record))
        XCTAssertEqual(house.id, record.id)
        XCTAssertEqual(HousePackage.roomPackageURLs(in: store.packageURL(for: record)).count, pkg.rooms.count)
    }

    func testUTTypeAndLibraryItem() {
        XCTAssertEqual(UTType.houseScan.identifier, "io.github.itsmebablu.dwalkscan.house")
        XCTAssertTrue(UTType.houseScan.conforms(to: .package))
        let pkg = housePackage()
        let item = LibraryItem.house(pkg.record)
        XCTAssertEqual(item.id, pkg.record.id); XCTAssertEqual(item.name, "Maison")
        XCTAssertEqual(store.packageURL(for: item), location.housePackageURL(for: pkg.record.id))
    }

    func testExportSubjectForHouse() throws {
        let pkg = housePackage(name: "Villa/Test")
        try store.saveHouse(pkg)
        let url = store.packageURL(for: pkg.record)
        let subject = ExportSubject(record: pkg.record, house: pkg.house, packageURL: url)
        XCTAssertEqual(subject.kind, .house)
        XCTAssertEqual(ExportService.folderName(for: subject), "Villa-Test")
        XCTAssertEqual(ExportService.fileName(for: subject, format: .pdf), "Villa-Test.pdf")
        let formats = ExportService.availableFormats(for: subject)
        XCTAssertTrue(formats.contains(.usdzParametric), "house.usdz présent")
        XCTAssertFalse(formats.contains(.usdzMesh), "pas de maillage brut pour une maison")

        let service = ExportService()
        let json = try service.export(subject, format: .json)
        let decoded = try RoomPackage.decoder.decode(House.self, from: Data(contentsOf: json))
        XCTAssertEqual(decoded, pkg.house, "le JSON d'une maison est la maison entière")
        let pdf = try service.export(subject, format: .pdf)
        XCTAssertTrue(try Data(contentsOf: pdf).starts(with: Array("%PDF".utf8)))
        let usdz = try service.export(subject, format: .usdzParametric)
        XCTAssertEqual(try Data(contentsOf: usdz), Data([0, 1, 2]))

        let readme = ArchiveExporter.readme(subject: subject, files: [("Villa-Test.pdf", .pdf)], locale: Locale(identifier: "fr_FR"))
        XCTAssertTrue(readme.contains("Villa/Test"))
        XCTAssertTrue(readme.contains(String(localized: "story.ground")), "un niveau par ligne")
        let zip = try service.export(subject, format: .zip)
        XCTAssertGreaterThan(try Data(contentsOf: zip).count, 1000)

        let saved = try store.saveExport(pdf, for: subject)
        XCTAssertEqual(saved.deletingLastPathComponent().lastPathComponent, "Villa-Test")
    }

    func testAssembleBuildsHouseAndNestedRoomsWithCaptures() throws {
        let structure = SyntheticRooms.twoRoomApartment()
        let firstID = structure.rooms[0].id
        let extras = [firstID: HousePackage.RoomExtras(capturedRoomData: Data("room".utf8), usdzData: Data([7]), usdzMeshData: nil)]
        let pkg = try HousePackage.assemble(structure: structure, name: "Appartement", capturedStructureData: Data("structure".utf8), usdzData: Data([1]), roomExtras: extras)
        XCTAssertEqual(pkg.house.name, "Appartement")
        XCTAssertEqual(pkg.rooms.count, 2)
        XCTAssertEqual(pkg.rooms.map(\.plan), pkg.house.allRooms, "un .roomscan par plan, même ordre")
        let first = try XCTUnwrap(pkg.rooms.first { $0.record.id == firstID })
        XCTAssertEqual(first.capturedRoomData, Data("room".utf8)); XCTAssertEqual(first.usdzData, Data([7]))
        XCTAssertEqual(first.scan?.id, firstID, "scan.json de la pièce")
        XCTAssertNotNil(first.thumbnailPNG)
        let second = try XCTUnwrap(pkg.rooms.first { $0.record.id != firstID })
        XCTAssertNil(second.capturedRoomData, "pas de capture fournie → nil")
        XCTAssertEqual(pkg.capturedStructureData, Data("structure".utf8)); XCTAssertEqual(pkg.usdzData, Data([1]))
        XCTAssertNotNil(pkg.thumbnailPNG)
        XCTAssertEqual(pkg.record.roomCount, 2); XCTAssertEqual(pkg.record.storyCount, 1)
        try store.saveHouse(pkg)
        XCTAssertEqual(try store.house(for: pkg.record), pkg.house, "rien à recalculer juste après l'assemblage")
    }

    func testRoomJSONStaysAFloorPlan() throws {
        let plan = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon")
        let subject = ExportSubject(record: RoomRecord(plan: plan), plan: plan, packageURL: nil)
        let data = try ExportService().data(for: subject.house, format: .json, title: "Salon")
        XCTAssertEqual(try RoomPackage.decoder.decode(FloorPlan.self, from: data), plan)
        XCTAssertEqual(ExportService.folderName(for: subject), "Salon")
    }
}

extension HousePackageTests {
    func testPrivateConnectedDividerVisualReviewRetainsSourceBytes() throws {
        guard let input = ProcessInfo.processInfo.environment["DWALK_NATIVE_HOUSE_REPLAY"],
              let output = ProcessInfo.processInfo.environment["DWALK_NATIVE_TOPOLOGY_REVIEW"] else {
            throw XCTSkip("Private native topology review paths absent; no native visual acceptance")
        }
        let source = URL(fileURLWithPath:input),destination = URL(fileURLWithPath:output)
        guard !destination.standardizedFileURL.path.hasPrefix(source.standardizedFileURL.path+"/") else { throw CocoaError(.fileWriteNoPermission) }
        try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let packages = try FileManager.default.contentsOfDirectory(at:source,includingPropertiesForKeys:nil).filter {$0.pathExtension == FileLayout.housePackageExtension}
        XCTAssertFalse(packages.isEmpty)
        var report:[[String:Any]] = []
        for package in packages.sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
            let file = package.appendingPathComponent("structure.json"),bytes = try Data(contentsOf:file)
            let structure = try RoomPackage.decoder.decode(StructureInput.self,from:bytes)
            var builder = FloorPlanBuilder();builder.alignToLongestWall = false
            var baseline:[FloorPlan] = [],trial:[FloorPlan] = [],repairedTrial:[FloorPlan] = []
            var repairCount = 0
            for scan in structure.rooms {
                let plan = builder.build(from:scan,name:"")
                baseline += RoomRegionBuilder.rooms(from:plan,scan:scan)
                trial += RoomRegionBuilder.rooms(from:plan,scan:scan,useConnectedDividers:true)
                let sourceHouse = House(id:scan.id,name:"",stories:[.init(index:scan.story,rooms:[plan])])
                let proposal = PlanAdjustmentEngine.propose(sourceHouse,tolerance:0.05)
                repairCount += proposal.changes.count
                for repaired in proposal.adjusted.allRooms {
                    repairedTrial += RoomRegionBuilder.rooms(from:repaired,scan:scan,useConnectedDividers:true)
                }
                XCTAssertEqual(proposal.original,sourceHouse)
                XCTAssertTrue(proposal.changes.allSatisfy {
                    $0.before.start.distance(to:$0.after.start)<=0.05+1e-8 &&
                    $0.before.end.distance(to:$0.after.end)<=0.05+1e-8
                })
            }
            var renderer = PlanRenderer();renderer.options.showDimensions = false
            let id = structure.id.uuidString
            let observedHouse = House(id:structure.id,name:"Observed native replay",stories:[.init(index:0,rooms:baseline)])
            let observedGraph = HouseWallGraph(house:observedHouse)
            for wall in observedGraph.walls where wall.footprints.isEmpty {
                print("NATIVE_IFC_EMPTY_FOOTPRINT case=\(id) wall=\(wall.id) sources=\(wall.sourceWallIds.sorted {$0.uuidString<$1.uuidString}) segment=\(wall.segment) hosts=\(observedGraph.openingHosts.filter {$0.wallIDs.contains(wall.id)}.map(\.openingID))")
            }
            let nativeOptions = try RevitScanEvidence.options(house:observedHouse,structureData:bytes)
            try RevitIFCExporter.export(house:observedHouse,options:nativeOptions)
                .write(to:destination.appendingPathComponent(id+"-observed.ifc"),options:.atomic)
            for (name,rooms) in [("baseline",baseline),("trial",trial),("repaired-trial",repairedTrial)] {
                let house = House(id:structure.id,name:name,stories:[.init(index:0,rooms:rooms)])
                let image = try XCTUnwrap(renderer.pngData(house,pixels:.init(width:1600,height:1600)))
                try image.write(to:destination.appendingPathComponent(id+"-"+name+".png"),options:.atomic)
            }
            report.append(["id":id,"baseline":baseline.count,"trial":trial.count,
                "repairedTrial":repairedTrial.count,"proposedWallRepairs":repairCount,
                "repairedAreas":repairedTrial.map {Polygon2D.area($0.floorPolygon)},
                "regions":trial.map { room -> [String:Any] in ["label":room.label.rawValue,"area":Polygon2D.area(room.floorPolygon),
                    "vertices":room.floorPolygon.map {["x":$0.x,"y":$0.y]},"walls":room.walls.map {$0.id.uuidString}] }])
            XCTAssertEqual(try Data(contentsOf:file),bytes)
        }
        try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys,.prettyPrinted]).write(to:destination.appendingPathComponent("topology.json"),options:.atomic)
    }
    func testSavedHouseAdjustmentRetainsThicknessEvidenceAndRejectsStalePreview() throws {
        let package = housePackage(),url = location.housePackageURL(for:package.house.id)
        try package.write(to:url)
        let sourceBytes = try Data(contentsOf:url.appendingPathComponent(FileLayout.HousePackageFile.house))
        let room = try XCTUnwrap(package.house.allRooms.first),wall = try XCTUnwrap(room.walls.first)
        let measurement = SharedWallMeasurement(roomIDs:[room.id],wallIDs:[wall.id],thickness:0.24,source:.manuallyVerified,locked:true)
        let floor = ProjectLayoutRevision.Floor(id:package.house.id,name:"Accepted",order:0,elevation:0,house:package.house,sources:[],wallMeasurements:[measurement])
        let revision = ProjectLayoutRevision(projectID:package.house.id,revision:1,floors:[floor],unresolved:["Keep this finding"])
        try ProjectLayoutStore.apply(revision,expectedRevision:nil,root:url)
        var adjusted = package.house;adjusted.name = "Adjusted display"
        let written = try ProjectLayoutStore.applyHouseAdjustment(original:package.house,adjusted:adjusted,expectedRevision:1,root:url)
        XCTAssertEqual(written.current.floors[0].wallMeasurements,[measurement])
        XCTAssertEqual(written.current.unresolved,revision.unresolved)
        XCTAssertEqual(written.current.floors[0].architecturalHouse.allRooms.first(where:{$0.id == room.id})?.walls.first(where:{$0.id == wall.id})?.thickness,0.24)
        XCTAssertEqual(try Data(contentsOf:url.appendingPathComponent(FileLayout.HousePackageFile.house)),sourceBytes)
        XCTAssertThrowsError(try ProjectLayoutStore.applyHouseAdjustment(original:package.house,adjusted:adjusted,expectedRevision:1,root:url))
        try ProjectLayoutStore.undo(root:url,projectID:package.house.id,expectedRevision:2)
        XCTAssertEqual(try ProjectLayoutStore.read(root:url,projectID:package.house.id)?.current.floors[0],floor)
    }
}

extension HousePackageTests {
    /// Opt-in private replay. Native user packages stay outside the repository;
    /// all production reads/migrations run against disposable copies.
    func testPrivateNativeHouseReplayPreservesCapturedEvidence() throws {
        guard let path = ProcessInfo.processInfo.environment["DWALK_NATIVE_HOUSE_REPLAY"] else {
            throw XCTSkip("Private native scan corpus not supplied; synthetic tests do not establish native replay acceptance")
        }
        let source = URL(fileURLWithPath:path,isDirectory:true)
        let fm = FileManager.default
        let packages = try fm.contentsOfDirectory(at:source,includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == FileLayout.housePackageExtension }.sorted {$0.lastPathComponent < $1.lastPathComponent}
        XCTAssertFalse(packages.isEmpty)
        func hashes(_ folder:URL) throws -> [String:String] {
            let base = folder.resolvingSymlinksInPath().standardizedFileURL
            let files = try XCTUnwrap(fm.enumerator(at:base,includingPropertiesForKeys:[.isRegularFileKey]))
            var result:[String:String] = [:]
            for case let file as URL in files where try file.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile == true {
                let resolved = file.resolvingSymlinksInPath().standardizedFileURL
                XCTAssertTrue(resolved.pathComponents.starts(with:base.pathComponents))
                let relative = resolved.pathComponents.dropFirst(base.pathComponents.count).joined(separator:"/")
                result[relative] = SHA256.hash(data:try Data(contentsOf:file)).map { String(format:"%02x",$0) }.joined()
            }
            return result
        }
        let originalHashes = try hashes(source)
        var report:[[String:Any]] = [],failures:[String] = []
        for original in packages {
            let copy = location.housesURL.appendingPathComponent(original.lastPathComponent)
            try fm.copyItem(at:original,to:copy)
            let before = try hashes(copy)
            do {
                let record = try HousePackage.readRecord(from:copy)
                let raw = try RoomPackage.decoder.decode(House.self,from:Data(contentsOf:copy.appendingPathComponent(FileLayout.HousePackageFile.house)))
                let journal = try ProjectLayoutStore.read(root:copy,projectID:raw.id)
                let loaded = try store.house(for:record)
                XCTAssertEqual(loaded.id,raw.id)
                XCTAssertEqual(Set(loaded.allRooms.map(\.id)).count,loaded.allRooms.count)
                if let journal { XCTAssertEqual(loaded,journal.current.floors.first?.house) }
                var entry:[String:Any] = ["id":raw.id.uuidString,"rawRooms":raw.allRooms.count,
                    "loadedRooms":loaded.allRooms.count,"acceptedRevision":journal?.current.revision ?? 0,
                    "rawLabels":raw.allRooms.map {$0.label.rawValue},"loadedLabels":loaded.allRooms.map {$0.label.rawValue}]
                if let structure = try HousePackage.readStructure(from:copy) {
                    let planning = try CaptureObservationRecovery.applying(HouseCaptureObservationStore.read(in:copy),to:structure)
                    let rebuilt = try HouseBuilder().build(from:planning,name:record.name)
                    XCTAssertEqual(rebuilt,try HouseBuilder().build(from:planning,name:record.name),"Native replay must be deterministic")
                    entry["sourceRoomCount"] = structure.rooms.count
                    entry["rebuiltRooms"] = rebuilt.allRooms.count
                    entry["rebuiltLabels"] = rebuilt.allRooms.map {$0.label.rawValue}
                    entry["rebuiltRoomAreas"] = rebuilt.allRooms.map { Polygon2D.area($0.floorPolygon) }
                    entry["rebuiltValidPolygons"] = rebuilt.allRooms.filter { Polygon2D.triangulation($0.floorPolygon).complete }.count
                }
                let after = try hashes(copy)
                // Library migration may update only these derived root files.
                let mutable = Set([FileLayout.HousePackageFile.house,FileLayout.HousePackageFile.meta,FileLayout.HousePackageFile.thumbnail])
                for (file,hash) in before where !mutable.contains(file) {
                    XCTAssertEqual(after[file],hash,"Captured/source/companion bytes changed: \(original.lastPathComponent)/\(file)")
                }
                report.append(entry)
            } catch {
                failures.append(original.lastPathComponent+": "+String(describing:error))
            }
        }
        XCTAssertEqual(try hashes(source),originalHashes,"Private source snapshot must stay byte-for-byte unchanged")
        if let output = ProcessInfo.processInfo.environment["DWALK_NATIVE_REPLAY_REPORT"] {
            let value:[String:Any] = ["packages":report,"failures":failures,"sourceFileCount":originalHashes.count,
                "scope":"Actual saved scan replay and source preservation; no field accuracy or physical geometry ground truth established"]
            try JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.prettyPrinted]).write(to:URL(fileURLWithPath:output),options:.atomic)
        }
        XCTAssertTrue(failures.isEmpty,failures.joined(separator:"\n"))
    }
}
