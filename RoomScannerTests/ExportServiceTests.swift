import XCTest
import SceneKit
@testable import RoomScanner

final class ExportServiceTests: XCTestCase {
    private var tmp: URL!
    private var record: RoomRecord!
    private var house: House!

    override func setUpWithError() throws {
        tmp = FileManager.default.temporaryDirectory.appendingPathComponent("ExportServiceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let plan = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon")
        record = RoomRecord(id: plan.id, name: "Salon / Séjour: test", label: .livingRoom, areaM2: 12, storyIndex: 0)
        house = House(room: plan)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: tmp) }
    func testSingleRoomCorrectionUsesStableIdentityAcceptedGeometryAndUndo() throws {
        let plan = try XCTUnwrap(house.allRooms.first)
        let first = ExportSubject(record:record,plan:plan,packageURL:tmp)
        let reopened = ExportSubject(record:record,plan:plan,packageURL:tmp)
        XCTAssertEqual(first.house.id,plan.id);XCTAssertEqual(reopened.house.id,plan.id)
        let wall = try XCTUnwrap(plan.walls.first)
        let original = ProjectLayoutRevision.Floor(id:plan.id,name:plan.name,order:0,elevation:nil,house:first.house,sources:[])
        var corrected = original
        corrected.wallMeasurements = [.init(roomIDs:[plan.id],wallIDs:[wall.id],thickness:0.31,source:.manuallyVerified,locked:true)]
        let before = ProjectLayoutRevision(projectID:plan.id,revision:1,floors:[original],unresolved:[])
        let after = ProjectLayoutRevision(projectID:plan.id,revision:2,floors:[corrected],unresolved:[])
        let rawURL = tmp.appendingPathComponent("scan.json"),raw = Data("retained-original-evidence".utf8)
        try raw.write(to:rawURL)
        try ProjectLayoutStore.begin(original:before,adjusted:after,root:tmp)
        let resolved = try reopened.resolvingAcceptedLayout()
        XCTAssertEqual(resolved.acceptedLayout?.revision,2)
        XCTAssertEqual(try XCTUnwrap(resolved.house.allRooms[0].walls.first(where:{$0.id == wall.id})).thickness,0.31,accuracy:1e-10)
        XCTAssertTrue(ExportService.availableFormats(for:reopened).contains(.usdzParametric))
        try ProjectLayoutStore.undo(root:tmp,projectID:plan.id,expectedRevision:2)
        let undone = try first.resolvingAcceptedLayout()
        XCTAssertEqual(undone.house.allRooms[0].walls,plan.walls)
        XCTAssertEqual(try Data(contentsOf:rawURL),raw)
    }

    func testFileNameIsSanitized() {
        XCTAssertEqual(ExportService.fileName(for: record, format: .pdf), "Salon - Séjour- test.pdf")
        XCTAssertEqual(ExportService.fileName(for: record, format: .usdzMesh), "Salon - Séjour- test-mesh.usdz")
        for bad in ["..", ".", "...", "", "  "] {
            var r = record!; r.name = bad
            XCTAssertEqual(ExportService.folderName(for: r), "room", "« \(bad) » ne doit pas remonter dans l'arborescence")
        }
    }

    func testVectorExportsRespectMeasurementUnit() throws {
        for format in [ExportFormat.svg, .dxf] {
            let meters = try ExportService(locale:Locale(identifier:"en_US"),unit: .meters).data(for: house, format: format, title: "Units")
            let millimeters = try ExportService(locale:Locale(identifier:"en_US"),unit: .millimeters).data(for: house, format: format, title: "Units")
            XCTAssertNotEqual(meters, millimeters)
            let text = try XCTUnwrap(String(data: meters, encoding: format == .svg ? .utf8 : .windowsCP1252))
            XCTAssertTrue(text.contains("4.00 m"))
            XCTAssertFalse(text.contains("4000 mm"))
        }
    }

    func testScratchDirectoriesAreUniqueAndPurgedByAge() throws {
        let a = try ExportService.scratchDirectory(), b = try ExportService.scratchDirectory()
        XCTAssertNotEqual(a, b)
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path), "un second export n'efface pas le premier")
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-7200)], ofItemAtPath: a.path)
        _ = try ExportService.scratchDirectory()
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.path), "purgé après une heure")
        XCTAssertTrue(FileManager.default.fileExists(atPath: b.path))
    }

    func testGeneratedFormatsAreWritten() throws {
        let service = ExportService(locale: Locale(identifier: "fr_FR"))
        for format in [ExportFormat.pdf, .png, .svg, .dxf, .json, .obj, .stl, .ply] {
            let url = try service.export(house, record: record, format: format, packageURL: nil, to: tmp)
            let data = try Data(contentsOf: url)
            XCTAssertGreaterThan(data.count, 200, format.rawValue)
            switch format {
            case .pdf: XCTAssertEqual(String(decoding: data.prefix(5), as: UTF8.self), "%PDF-")
            case .png: XCTAssertEqual(Array(data.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
            case .svg: XCTAssertTrue(String(decoding: data.prefix(40), as: UTF8.self).contains("<?xml"))
            case .dxf: XCTAssertTrue(String(decoding: data, as: UTF8.self).hasSuffix("0\nEOF\n"))
            case .json:
                let plan = try RoomPackage.decoder.decode(FloorPlan.self, from: data)
                XCTAssertEqual(plan, house.allRooms[0])
            case .obj: XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\ng walls\n"))
            case .stl: XCTAssertEqual((data.count - 84) % 50, 0)
            case .ply: XCTAssertTrue(String(decoding: data.prefix(4), as: UTF8.self) == "ply\n")
            default: break
            }
        }
    }

    func testUSDZIsCopiedFromPackage() throws {
        let pkg = tmp.appendingPathComponent("x.roomscan", isDirectory: true)
        try FileManager.default.createDirectory(at: pkg, withIntermediateDirectories: true)
        try Data("usdz".utf8).write(to: pkg.appendingPathComponent(FileLayout.PackageFile.usdz))
        let url = try ExportService().export(house, record: record, format: .usdzParametric, packageURL: pkg, to: tmp)
        XCTAssertEqual(try Data(contentsOf: url), Data("usdz".utf8))
        XCTAssertThrowsError(try ExportService().export(house, record: record, format: .usdzParametric, packageURL: nil, to: tmp))
    }

    func testUnavailableFormatsThrow() {
        XCTAssertThrowsError(try ExportService().export(house, record: record, format: .usdzMesh, packageURL: nil, to: tmp), "pas de maillage de scan")
        var scan = ExportService(); scan.meshSource = .scan
        XCTAssertThrowsError(try scan.export(house, record: record, format: .obj, packageURL: nil, to: tmp), "source scan sans room-mesh.usdz")
    }

    func testAvailableFormatsDependOnPackage() throws {
        XCTAssertEqual(ExportService.availableFormats(packageURL: nil), [.pdf, .png, .svg, .dxf, .obj, .stl, .ply, .json, .zip])
        let pkg = tmp.appendingPathComponent("y.roomscan", isDirectory: true)
        try FileManager.default.createDirectory(at: pkg, withIntermediateDirectories: true)
        try Data("u".utf8).write(to: pkg.appendingPathComponent(FileLayout.PackageFile.usdz))
        try Data("m".utf8).write(to: pkg.appendingPathComponent(FileLayout.PackageFile.usdzMesh))
        XCTAssertEqual(ExportService.availableFormats(packageURL: pkg), [.pdf, .png, .svg, .dxf, .usdzParametric, .usdzMesh, .obj, .stl, .ply, .json, .zip])
        XCTAssertTrue(ExportService.hasScanMesh(packageURL: pkg))
        let url = try ExportService().export(house, record: record, format: .usdzMesh, packageURL: pkg, to: tmp)
        XCTAssertEqual(try Data(contentsOf: url), Data("m".utf8))
        XCTAssertTrue(url.lastPathComponent.hasSuffix("-mesh.usdz"))
    }
    /// Writes all generated exports to `<tmp>/RoomScannerExportSamples` for inspection
    /// (Preview, Inkscape, LibreCAD...); path is logged.
    func testWriteSamplesForInspection() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("RoomScannerExportSamples", isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        let service = ExportService(locale: Locale(identifier: "fr_FR"))
        let lPlan = FloorPlanBuilder().build(from: SyntheticRooms.lShapedRoom(), name: "Chambre en L")
        let lRecord = RoomRecord(id: lPlan.id, name: "Chambre en L", label: .bedroom, areaM2: 24, storyIndex: 0)
        for (h, r) in [(house!, record!), (House(room: lPlan), lRecord)] {
            for format in [ExportFormat.pdf, .png, .svg, .dxf, .json, .obj, .stl, .ply] {
                try service.export(h, record: r, format: format, packageURL: nil, to: dir)
            }
        }
        print("Export samples: \(dir.path)")
    }
}


extension ExportServiceTests {
    private func acceptedHouseSubject() throws -> (ExportSubject,ProjectLayoutRevision,URL) {
        let plan = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Measured room")
        let house = House(room:plan),record = HouseRecord(house:house)
        let package = tmp.appendingPathComponent("accepted.housescan",isDirectory:true)
        try HousePackage(record:record,house:house,rooms:[],usdzData:Data("original native model".utf8)).write(to:package)
        let wall = try XCTUnwrap(plan.walls.first)
        let thickness = SharedWallMeasurement(roomIDs:[plan.id],wallIDs:[wall.id],thickness:0.24,source:.manuallyVerified,locked:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[],wallMeasurements:[thickness])
        let revision = ProjectLayoutRevision(projectID:house.id,revision:1,floors:[floor],unresolved:[])
        try ProjectLayoutStore.apply(revision,expectedRevision:nil,root:package)
        return (ExportSubject(record:record,house:house,packageURL:package),revision,package)
    }
    func testAcceptedHouseModelUsesFrozenLayoutInsteadOfOriginalUSDZ() throws {
        let (subject,revision,package) = try acceptedHouseSubject()
        let frozen = try subject.resolvingAcceptedLayout()
        XCTAssertEqual(frozen.acceptedLayout,revision)
        XCTAssertEqual(frozen.house.allRooms[0].walls[0].thickness,0.24)
        var next = revision;next.revision = 2;next.floors[0].wallMeasurements?[0].thickness = 0.30
        try ProjectLayoutStore.apply(next,expectedRevision:1,root:package)
        XCTAssertEqual(try frozen.resolvingAcceptedLayout().acceptedLayout,revision)
        let output = try ExportService().export(frozen,format:.usdzParametric,to:tmp.appendingPathComponent("models"))
        XCTAssertEqual(Array(try Data(contentsOf:output).prefix(4)),[0x50,0x4b,0x03,0x04])
        let scene = try SCNScene(url:output,options:nil)
        XCTAssertNotNil(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("floor_"+revision.floors[0].id.uuidString),recursively:true))
        XCTAssertNotNil(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("room_"+revision.floors[0].house.allRooms[0].id.uuidString),recursively:true))
        XCTAssertEqual(try Data(contentsOf:package.appendingPathComponent(FileLayout.HousePackageFile.usdz)),Data("original native model".utf8))
        if let root = ProcessInfo.processInfo.environment["DWALK_LEGACY_EXPORT_FIXTURE"] {
            let folder = URL(fileURLWithPath:root,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let target = folder.appendingPathComponent("accepted-house.usdz")
            try Data(contentsOf:output).write(to:target,options:.atomic)
            try RoomPackage.encoder.encode(revision).write(to:folder.appendingPathComponent("accepted-layout.json"),options:.atomic)
            // Compare the public export route with the accepted pre-native mesh;
            // this checks conversion consistency, not physical scan accuracy.
            let expected:[[String:Any]] = revision.floors.flatMap { floor in
                let mesh = ProjectArchitecturalMesh.build(floor)
                return Array(Set(mesh.groups.map(\.name))).sorted().map { key -> [String:Any] in
                    let parts = key.components(separatedBy:"/")
                    let indices = mesh.groups.filter { $0.name == key }.flatMap { mesh.triangles[$0.triangles] }.flatMap { [$0.x,$0.y,$0.z] }
                    let points = indices.map { mesh.positions[Int($0)] },elevation = Float(floor.elevation ?? 0)
                    return ["floor":ProjectUSDCExporter.name("floor_"+floor.id.uuidString),
                            "room":ProjectUSDCExporter.name("room_"+String(parts[1].dropFirst(5).prefix(36))),
                            "element":ProjectUSDCExporter.name(parts[2]),"triangles":indices.count/3,
                            "min":[points.map(\.x).min()!,points.map(\.y).min()!+elevation,points.map(\.z).min()!],
                            "max":[points.map(\.x).max()!,points.map(\.y).max()!+elevation,points.map(\.z).max()!]]
                }
            }
            try JSONSerialization.data(withJSONObject:expected,options:[.sortedKeys,.prettyPrinted]).write(to:folder.appendingPathComponent("expected.json"),options:.atomic)
        }
    }
    func testAcceptedLayoutOffersModelEvenWithoutOriginalModelAndFailureKeepsDestination() throws {
        var (subject,_,package) = try acceptedHouseSubject()
        try FileManager.default.removeItem(at:package.appendingPathComponent(FileLayout.HousePackageFile.usdz))
        subject.usdzURL = nil
        XCTAssertTrue(ExportService.availableFormats(for:subject).contains(.usdzParametric))
        let service = ExportService(),destination = tmp.appendingPathComponent(ExportService.fileName(for:subject,format:.usdzMesh))
        let original = Data("last good export".utf8);try original.write(to:destination)
        XCTAssertThrowsError(try service.export(subject,format:.usdzMesh,to:tmp))
        XCTAssertEqual(try Data(contentsOf:destination),original)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath:tmp.path).contains(where:{$0.hasPrefix(".export-writing-")}))
    }
    func testExportDoesNotReplaceDirectoryAtFileDestination() throws {
        let subject = ExportSubject(record:record,house:house,packageURL:nil)
        let destination = tmp.appendingPathComponent(ExportService.fileName(for:subject,format:.json),isDirectory:true)
        try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:false)
        let retained = destination.appendingPathComponent("keep.txt");try Data("keep".utf8).write(to:retained)
        XCTAssertThrowsError(try ExportService().export(subject,format:.json,to:tmp))
        XCTAssertEqual(try Data(contentsOf:retained),Data("keep".utf8))
    }
    func testAcceptedTypedEvidenceIsFrozenAndMissingEvidenceCannotReplaceExistingModel() throws {
        let (subject,original,package) = try acceptedHouseSubject()
        let floor = original.floors[0],room = floor.house.allRooms[0]
        let empty = ElementMeasurement.Document(projectID:original.projectID)
        let (snapshot,observation) = try ElementMeasurementEntry.make(document:empty,floor:floor,roomID:room.id,
            elementID:room.openings[0].id,quantity:.openingHeight,source:.laser,values:[1.9])
        let document = try ElementMeasurementStore.append(root:package,projectID:original.projectID,expectedRevision:0,
            floor:floor,snapshots:[snapshot],observations:[observation])
        var revision = original;revision.revision += 1
        revision.floors[0] = try ElementDimensionOverride.propose(observation,document:document,floor:floor).adjusted
        try ProjectLayoutStore.apply(revision,expectedRevision:1,root:package)
        let frozen = try subject.resolvingAcceptedLayout()
        XCTAssertEqual(frozen.acceptedLayout,revision);XCTAssertEqual(frozen.acceptedMeasurementEvidence,document)
        try FileManager.default.removeItem(at:ElementMeasurementStore.url(root:package,projectID:original.projectID))
        XCTAssertEqual(try frozen.resolvingAcceptedLayout().acceptedMeasurementEvidence,document)
        #if os(macOS)
        let zip = try ExportService().export(frozen,format:.zip,to:tmp.appendingPathComponent("frozen-evidence"))
        let unpacked = tmp.appendingPathComponent("evidence-unpacked")
        let unzip = Process();unzip.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        unzip.arguments = ["-q",zip.path,"-d",unpacked.path];try unzip.run();unzip.waitUntilExit()
        XCTAssertEqual(unzip.terminationStatus,0)
        let evidenceURL = unpacked.appendingPathComponent(ExportService.folderName(for:frozen)).appendingPathComponent("Data/element-measurements.json")
        XCTAssertEqual(try JSONDecoder().decode(ElementMeasurement.Document.self,from:Data(contentsOf:evidenceURL)),document)
        #endif
        let destination = tmp.appendingPathComponent(ExportService.fileName(for:subject,format:.usdzParametric))
        let old = Data("existing good model".utf8);try old.write(to:destination)
        XCTAssertThrowsError(try ExportService().export(subject,format:.usdzParametric,to:tmp))
        XCTAssertEqual(try Data(contentsOf:destination),old)
    }
    func testFrozenOriginalDoesNotAdoptALaterAcceptedModelAndRecoveryDirectoryIsKept() throws {
        var (subject,_,_) = try acceptedHouseSubject()
        subject.layoutSnapshot = .original;subject.usdzURL = nil
        XCTAssertFalse(ExportService.availableFormats(for:subject).contains(.usdzParametric))
        let destination = tmp.appendingPathComponent(ExportService.fileName(for:subject,format:.json))
        let backup = PackageReplacement.backup(for:destination)
        try FileManager.default.createDirectory(at:backup,withIntermediateDirectories:false)
        let retained = backup.appendingPathComponent("keep.txt");try Data("keep recovery".utf8).write(to:retained)
        XCTAssertThrowsError(try ExportService().export(subject,format:.json,to:tmp))
        XCTAssertEqual(try Data(contentsOf:retained),Data("keep recovery".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath:destination.path))
    }
    #if os(macOS)
    func testAcceptedArchiveIncludesOneFrozenRevision() throws {
        let (subject,revision,_) = try acceptedHouseSubject()
        let zip = try ExportService().export(subject,format:.zip,to:tmp.appendingPathComponent("delivery"))
        let out = tmp.appendingPathComponent("unpacked")
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        process.arguments = ["-q",zip.path,"-d",out.path];try process.run();process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus,0)
        let data = out.appendingPathComponent(ExportService.folderName(for:subject)).appendingPathComponent("Data/accepted-layout.json")
        XCTAssertEqual(try RoomPackage.decoder.decode(ProjectLayoutRevision.self,from:Data(contentsOf:data)),revision)
    }
    #endif
}
