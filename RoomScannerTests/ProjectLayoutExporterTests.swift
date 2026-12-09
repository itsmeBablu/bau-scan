import XCTest
import ModelIO
@testable import RoomScanner
final class ProjectLayoutExporterTests:XCTestCase {
    func testRenamedFloorManifestAndRevisionSnapshot() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Dachgeschoss",order:3,elevation:6,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:2,floors:[floor],unresolved:["Roof window needs review"])
        let output = root.appendingPathComponent("Haus Müller.zip")
        try ProjectLayoutExporter.write(revision,projectName:"Haus Müller",locale:Locale(identifier:"de_DE"),unit:.meters,to:output)
        XCTAssertGreaterThan(try Data(contentsOf:output).count,100)
        #if os(macOS)
        let extracted = root.appendingPathComponent("extracted")
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        process.arguments = ["-q",output.path,"-d",extracted.path]
        try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        let bundle = extracted.appendingPathComponent("Haus Müller")
        let manifestData = try Data(contentsOf:bundle.appendingPathComponent("manifest.json"))
        let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:manifestData)
        XCTAssertTrue(manifest.files.contains("Haus Müller.ifc"))
        XCTAssertTrue(manifest.files.contains("accepted-layout.json"))
        for file in manifest.files { XCTAssertTrue(FileManager.default.fileExists(atPath:bundle.appendingPathComponent(file).path)) }
        XCTAssertNil(manifest.formatLimitations["usdc"])
        XCTAssertEqual(manifest.revision,2)
        XCTAssertEqual(manifest.floors.map(\.name),["Dachgeschoss"])
        XCTAssertEqual(manifest.floors[0].elevation,6)
        XCTAssertTrue(manifest.floors[0].files.contains("Layouts/03_Dachgeschoss.pdf"))
        XCTAssertTrue(manifest.floors[0].files.contains("Layouts/03_Dachgeschoss.ifc"))
        for file in manifest.floors[0].files { XCTAssertTrue(FileManager.default.fileExists(atPath:bundle.appendingPathComponent(file).path)) }
        XCTAssertEqual(try JSONDecoder().decode(ProjectLayoutRevision.self,from:Data(contentsOf:bundle.appendingPathComponent("accepted-layout.json"))),revision)
        #endif

        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let target = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:target,withIntermediateDirectories:true)
            try ProjectUSDCExporter.write(revision,to:target.appendingPathComponent("known-layout.usdc"))
            try RevitIFCExporter.export(house:floor.house).write(to:target.appendingPathComponent("known-layout.ifc"))
            try ProjectDrawingSet.pdf(revision,projectName:"Haus Müller",locale:Locale(identifier:"de_DE"),unit:.meters).write(to:target.appendingPathComponent("known-layout.pdf"))
        }
        XCTAssertEqual(revision.floors[0].house.allRooms[0].walls,room.walls)
        let usd = root.appendingPathComponent("elevation.usdc")
        try ProjectUSDCExporter.write(revision,to:usd)
        let imported = MDLAsset(url:usd)
        // The presentation floor slab extends below the finished floor datum.
        XCTAssertEqual(Double(imported.boundingBox.minBounds.y),6-room.displayFloorSlabThickness,accuracy:0.001)
        XCTAssertGreaterThan(imported.boundingBox.maxBounds.y,6)

    }
}

extension ProjectLayoutExporterTests {
    func testEmptySelectionDoesNotReplaceExistingDelivery() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let output = root.appendingPathComponent("existing.zip"),original = Data("existing delivery".utf8)
        try original.write(to:output)
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[],unresolved:[])
        XCTAssertThrowsError(try ProjectLayoutExporter.write(revision,projectName:"House",locale:.current,unit:.meters,to:output))
        XCTAssertEqual(try Data(contentsOf:output),original)
    }
}

extension ProjectLayoutExporterTests {
    func testManifestCanRepresentUnavailableFormatsWithoutInventingFiles() throws {
        let manifest = ProjectLayoutExporter.Manifest(projectID:UUID(),projectName:"House",revision:1,units:"metres",floors:[],unresolved:[],formatLimitations:["dwg":"Unavailable"],drawingUnits:"meters")
        let decoded = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:JSONEncoder().encode(manifest))
        XCTAssertEqual(decoded.formatLimitations["dwg"],"Unavailable")
        XCTAssertTrue(decoded.floors.isEmpty)
    }
}

extension ProjectLayoutExporterTests {
    func testCrossFloorStairLinksDoNotInvalidateIndividualDrawingSheets() throws {
        func floor(_ order:Int) -> ProjectLayoutRevision.Floor {
            let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room \(order)")
            return .init(id:UUID(),name:"Floor \(order)",order:order,elevation:Double(order)*3,house:House(room:room),sources:[],architecturalFeatures:[.init(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:[],sourceElementIDs:[])])
        }
        let lower = floor(0),upper = floor(1)
        let link = ProjectStairLink(id:UUID(),lowerFloorID:lower.id,upperFloorID:upper.id,lowerLandingID:try XCTUnwrap(lower.architecturalFeatures?.first?.id),upperLandingID:try XCTUnwrap(upper.architecturalFeatures?.first?.id))
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:3,floors:[lower,upper],unresolved:[],stairLinks:[link])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let destination = root.appendingPathComponent("linked-floors.zip")
        XCTAssertNoThrow(try ProjectLayoutExporter.write(revision,projectName:"Linked floors",locale:.current,unit:.meters,to:destination))
        XCTAssertGreaterThan(try Data(contentsOf:destination).count,100)
        XCTAssertEqual(revision.stairLinks,[link])
    }
}

extension ProjectLayoutExporterTests {
    func testFloorFoldersContainReportJSONAndGenuineUSDZ() throws {
        #if os(macOS)
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Upper floor",order:1,elevation:3,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let zip = root.appendingPathComponent("delivery.zip")
        try ProjectLayoutExporter.write(revision,projectName:"Villa",locale:.current,unit:.meters,floorFolders:true,to:zip)
        let unpack = Process();unpack.executableURL = URL(fileURLWithPath:"/usr/bin/unzip");unpack.arguments = ["-q",zip.path,"-d",root.path]
        try unpack.run();unpack.waitUntilExit();XCTAssertEqual(unpack.terminationStatus,0)
        let directory = root.appendingPathComponent("Villa/Floors/01_Upper floor")
        for name in ["01_Upper floor.json","01_Upper floor.pdf","01_Upper floor-Report.pdf","01_Upper floor.usdz"] { XCTAssertTrue(FileManager.default.fileExists(atPath:directory.appendingPathComponent(name).path),name) }
        let asset = MDLAsset(url:directory.appendingPathComponent("01_Upper floor.usdz"))
        XCTAssertGreaterThan(asset.count,0)
        XCTAssertEqual(Double(asset.boundingBox.minBounds.y),3-room.displayFloorSlabThickness,accuracy:0.001)
        #endif
    }
}

extension ProjectLayoutExporterTests {
    func testFormatSelectionOnlyWritesRequestedFloorFiles() throws {
        #if os(macOS)
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        for selection in [ProjectLayoutExporter.Selection.cad,.pdf,.reports,.jsonUSDZ] {
            let zip = root.appendingPathComponent(selection.id+".zip"),out = root.appendingPathComponent(UUID().uuidString)
            try ProjectLayoutExporter.write(revision,projectName:"Villa",locale:.current,unit:.meters,floorFolders:true,selection:selection,to:zip)
            let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip");process.arguments = ["-q",zip.path,"-d",out.path]
            try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
            let folder = out.appendingPathComponent("Villa/Floors/00_Ground")
            let names = try FileManager.default.contentsOfDirectory(atPath:folder.path).sorted()
            let expected:[String]
            switch selection {
            case .cad:expected = ["00_Ground.dxf"]
            case .pdf:expected = ["00_Ground-Report.pdf","00_Ground.pdf"]
            case .reports:expected = ["00_Ground-Report.pdf"]
            default:expected = ["00_Ground.json","00_Ground.usdz"]
            }
            XCTAssertEqual(names,expected.sorted())
        }
        #endif
    }
}

extension ProjectLayoutExporterTests {
    func testSavedReportsSnapshotDeduplicatesAndPreservesOriginalBytes() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),id = UUID()
        defer { try? FileManager.default.removeItem(at:root) }
        let report = ProjectReport(name:"Earlier survey",generatedAt:Date(),notes:"",scans:[],photos:[],unresolved:[])
        let bytes = try ProjectReportRenderer.pdf(report,locale:.current)
        _ = try ProjectArtifacts.save(bytes,extension:"pdf",root:root,projectID:id)
        _ = try ProjectArtifacts.save(bytes,extension:"pdf",root:root,projectID:id)
        let saved = try SavedProjectReports.snapshot(root:root,projectID:id)
        XCTAssertEqual(saved.count,1)
        XCTAssertEqual(saved.first?.data,bytes)
        XCTAssertEqual(saved.first?.sha256,ExportChecksum.digest(bytes))
        XCTAssertNil(saved.first?.requestID)
    }
}


extension ProjectLayoutExporterTests {
    func testProjectWithNoPreviousReportsHasEmptySnapshot() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertTrue(try SavedProjectReports.snapshot(root:root,projectID:UUID()).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath:root.path))
    }
}

extension ProjectLayoutExporterTests {
    func testTraceableMeshPreservesGeometryAndNamesSourceElements() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let house = House(room:room),id = UUID()
        let original = PlanMeshBuilder().build(house)
        let traceable = PlanMeshBuilder().traceable(house,floorID:id,floorName:"Upper floor")
        XCTAssertEqual(traceable.positions,original.positions)
        XCTAssertEqual(traceable.triangles,original.triangles)
        XCTAssertEqual(traceable.normals,original.normals)
        let names = traceable.groups.map(\.name).joined(separator:"\n")
        XCTAssertTrue(names.contains(id.uuidString));XCTAssertTrue(names.contains(room.id.uuidString))
        for wall in room.walls { XCTAssertTrue(names.contains(wall.id.uuidString)) }
        XCTAssertEqual(traceable.groups.reduce(0) { $0+$1.triangles.count },traceable.triangles.count)
        let text = String(decoding:MeshWriters.obj(traceable,name:"Upper floor"),as:UTF8.self)
        XCTAssertTrue(text.contains("/wall_"));XCTAssertTrue(text.contains("/room_"))
    }
}

extension ProjectLayoutExporterTests {
    func testBinaryUSDUsesOneResolvedFloorMeshWithoutDuplicatePartyWalls() throws {
        let house = try HouseBuilder().build(from:SyntheticRooms.twoRoomApartment(),name:"Apartment")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".usdc")
        defer { try? FileManager.default.removeItem(at:file) }
        try ProjectUSDCExporter.write(revision,to:file)
        let imported = MDLAsset(url:file)
        let meshes = imported.childObjects(of:MDLMesh.self).compactMap { $0 as? MDLMesh }
        let count = meshes.reduce(0) { total,mesh in
            total+(mesh.submeshes?.compactMap { $0 as? MDLSubmesh }.reduce(0) { $0+$1.indexCount/3 } ?? 0)
        }
        XCTAssertEqual(count,PlanMeshBuilder().build(house).triangles.count)
    }
}
