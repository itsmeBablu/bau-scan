import XCTest
import ModelIO
@testable import RoomScanner
final class ProjectLayoutExporterTests:XCTestCase {
    func testAcceptedTwoFloorIFCHandoffRetainsRevisionAndElevations() throws {
        guard let destination = ProcessInfo.processInfo.environment["DWALK_ACCEPTED_IFC_INSPECTION"] else {
            throw XCTSkip("Set an explicit local destination for independent accepted-project IFC inspection")
        }
        let floors = [0,1].map { index -> ProjectLayoutRevision.Floor in
            var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room \(index)")
            room.transform = .init(translation:.init(x:Double(index)*2,y:Double(index)),rotation:Double(index)*0.2)
            return .init(id:UUID(),name:"Floor \(index)",order:index,elevation:Double(index)*3.25,house:House(room:room),sources:[])
        }
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:7,floors:floors,unresolved:["Synthetic inspection; accuracy unknown"])
        let bytes = try RoomPackage.encoder.encode(revision)
        let root = URL(fileURLWithPath:destination,isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        try ProjectLayoutExporter.writeCustom(revision,projectName:"Accepted fixture",locale:Locale(identifier:"en"),unit:.meters,
            floorFolders:true,groupByFormatFolder:false,items:[.ifc,.json],includeCombinedRootUSDAndIFC:true,
            to:root.appendingPathComponent("accepted-project.zip"))
        XCTAssertEqual(try RoomPackage.encoder.encode(revision),bytes)
        try bytes.write(to:root.appendingPathComponent("expected-revision.json"),options:.atomic)
    }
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

extension ProjectLayoutExporterTests {
    func testGroupByFormatFolderUsesCleanFloorNamesAndSeparateFormatDirectories() throws {
        #if os(macOS)
        let room0 = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Living")
        let room1 = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Bedroom")
        let floor0 = ProjectLayoutRevision.Floor(id: UUID(), name: "Ground Floor", order: 0, elevation: 0, house: House(room: room0), sources: [])
        let floor1 = ProjectLayoutRevision.Floor(id: UUID(), name: "First Floor", order: 1, elevation: 3, house: House(room: room1), sources: [])
        let revision = ProjectLayoutRevision(projectID: UUID(), revision: 1, floors: [floor0, floor1], unresolved: [])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let zip = root.appendingPathComponent("Villa-PDF-DXF.zip")
        try ProjectLayoutExporter.writeCustom(
            revision,
            projectName: "Villa",
            locale: Locale(identifier: "en"),
            unit: .meters,
            floorFolders: false,
            groupByFormatFolder: true,
            items: [.pdf, .dxf, .png, .svg],
            includeCombinedRootUSDAndIFC: true,
            to: zip
        )

        let out = root.appendingPathComponent("unpacked")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-q", zip.path, "-d", out.path]
        try process.run(); process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)

        let bundle = out.appendingPathComponent("Villa")
        for expected in [
            "PDF/Ground Floor.pdf", "PDF/First Floor.pdf", "PDF/Villa-Drawings.pdf",
            "DXF/Ground Floor.dxf", "DXF/First Floor.dxf",
            "PNG/Ground Floor.png", "PNG/First Floor.png",
            "SVG/Ground Floor.svg", "SVG/First Floor.svg"
        ] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.appendingPathComponent(expected).path), expected)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("Floors").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("OBJ").path))
        #endif
    }

    func testPhotosOnlyCustomExportWritesOrganisedRoomFoldersWithoutFloorLayouts() throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let location = StorageLocation(kind: .local, documentsURL: root); try location.prepare()
        let scan = SyntheticRooms.rectangularRoom().scan
        let room = FloorPlanBuilder().build(from: scan, name: "Living Room")
        var package = RoomPackage(record: RoomRecord(plan: room), plan: room, scan: scan)
        let record = SurveyPhoto(id: UUID(), roomID: room.id, number: 1, pose: [1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1], timestamp: 1)
        package.surveyPhotos = [record]
        package.surveyPhotoAssets = [record.id: Data([0xff, 0xd8, 0xff, 0xd9])]
        let pkgURL = location.packageURL(for: room.id)
        try package.write(to: pkgURL)

        let ref = ProjectReference(kind: .room, itemID: room.id, library: "local")
        let project = RenovationProject(name: "Flat", references: [ref])
        let entry = ProjectLibraryEntry(reference: ref, title: room.name, date: Date(), area: 12, roomCount: 1, root: root, url: pkgURL)
        let org = [ref.id: ScanOrganization(level: 0, buildingName: "House A", kind: .room)]
        let zip = root.appendingPathComponent("Flat-Photos.zip")

        try ProjectLayoutExporter.writeCustom(
            nil,
            projectName: "Flat",
            locale: Locale(identifier: "en"),
            unit: .meters,
            groupByFormatFolder: true,
            items: [.photos],
            photoBundle: .init(project: project, entries: [entry], organization: org),
            to: zip
        )

        let out = root.appendingPathComponent("unpacked-photos")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-q", zip.path, "-d", out.path]
        try process.run(); process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)

        let levelFolder = StoryNaming.localizedName(for: 0, locale: Locale(identifier: "en"))
        let photoPath = "Flat/Photos/House A/\(ArchivePath.component("0."+levelFolder))/Living Room/Living Room.1.jpg"
        XCTAssertTrue(FileManager.default.fileExists(atPath: out.appendingPathComponent(photoPath).path), photoPath)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.appendingPathComponent("Flat/accepted-layout.json").path))
        #endif
    }

    func testFallbackRevisionStripsGenericWholeHomeNamesInFavorOfFloorName() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let location = StorageLocation(kind: .local, documentsURL: root); try location.prepare()
        let structure = SyntheticRooms.twoRoomApartment()
        let package = try HousePackage.assemble(structure: structure, name: "Whole home 8", capturedStructureData: Data(), usdzData: nil)
        let pkgURL = location.housePackageURL(for: package.record.id)
        try package.write(to: pkgURL)

        let ref = ProjectReference(kind: .house, itemID: package.record.id, library: "local")
        let project = RenovationProject(name: "Pascal 01", references: [ref])
        let entry = ProjectLibraryEntry(reference: ref, title: "Whole home 8", date: Date(), area: 24, roomCount: 2, root: root, url: pkgURL)

        let locale = Locale(identifier: "en")
        let orgDefault = [ref.id: ScanOrganization(level: 1, kind: .house)]
        let rev1 = try ProjectLayoutExporter.fallbackRevisionFromSavedScans(project: project, entries: [entry], organization: orgDefault, locale: locale)
        XCTAssertEqual(rev1.floors.first?.name, StoryNaming.localizedName(for: 1, locale: locale))

        let orgBasementNumbered = [ref.id: ScanOrganization(level: -1, number: 1, kind: .house)]
        let revBasement = try ProjectLayoutExporter.fallbackRevisionFromSavedScans(project: project, entries: [entry], organization: orgBasementNumbered, locale: locale)
        XCTAssertEqual(revBasement.floors.first?.name, ScanOrganization(level: -1, number: 1, kind: .house).displayName(locale: locale))

        let orgCustom = [ref.id: ScanOrganization(level: 1, kind: .house, layoutName: "Attic Studio")]
        let rev2 = try ProjectLayoutExporter.fallbackRevisionFromSavedScans(project: project, entries: [entry], organization: orgCustom, locale: locale)
        XCTAssertEqual(rev2.floors.first?.name, "Attic Studio")
    }
}


extension ProjectLayoutExporterTests {
    func testNativeUSDCIsExplicitAndIncludedInCompleteDelivery() {
        XCTAssertTrue(ProjectLayoutExporter.QuickPreset.allLayouts.items.contains(.usdc))
        XCTAssertTrue(ProjectLayoutExporter.Selection.everything.items.contains(.usdc))
        XCTAssertFalse(ProjectLayoutExporter.QuickPreset.allUSDZ.items.contains(.usdc))
        XCTAssertEqual(ProjectLayoutExporter.ExportItem.usdc.folderName,"USDC")
    }

    func testNativeModelsIncludeWholeBuildingWithoutOverwritingNamedFloors() throws {
        #if os(macOS)
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floors = ["Villa","Villa-Building"].enumerated().map { index,name in
            ProjectLayoutRevision.Floor(id:UUID(),name:name,order:index,elevation:Double(index)*3,house:House(room:room),sources:[])
        }
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:7,floors:floors,unresolved:[])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let zip = root.appendingPathComponent("models.zip")
        try ProjectLayoutExporter.writeCustom(revision,projectName:"Villa",locale:Locale(identifier:"en"),unit:.meters,groupByFormatFolder:true,items:[.usdc,.usdz,.obj,.json],to:zip)
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        process.arguments = ["-q",zip.path,"-d",root.path]
        try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        let bundle = root.appendingPathComponent("Villa")
        let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:Data(contentsOf:bundle.appendingPathComponent("manifest.json")))
        XCTAssertEqual(manifest.revision,7)
        XCTAssertEqual(Set(manifest.files).count,manifest.files.count)
        if ProjectUSDCExporter.usesNativeMaterialSchemaWriter { XCTAssertNil(manifest.formatLimitations["usdMaterials"]) }
        else { XCTAssertNotNil(manifest.formatLimitations["usdMaterials"]) }
        for floor in manifest.floors {
            for ext in ["usdc","usdz"] {
                let path = ext.uppercased()+"/"+floor.name+"."+ext
                XCTAssertTrue(floor.files.contains(path))
                let url = bundle.appendingPathComponent(path)
                let bytes = try Data(contentsOf:url)
                XCTAssertTrue(ext == "usdc" ? bytes.starts(with:Data("PXR-USDC".utf8)) : bytes.starts(with:[0x50,0x4b,0x03,0x04]))
                let model = MDLAsset(url:url)
                XCTAssertGreaterThan(model.count,0)
                XCTAssertEqual(Double(model.boundingBox.minBounds.y),(floor.elevation ?? 0)-room.displayFloorSlabThickness,accuracy:0.001)
            }
        }
        for path in ["USDC/Villa-2.usdc","USDZ/Villa-Building-2.usdz","OBJ/Villa-Building-2.obj"] {
            XCTAssertTrue(manifest.files.contains(path),path)
            let model = MDLAsset(url:bundle.appendingPathComponent(path))
            XCTAssertGreaterThan(model.count,0)
            XCTAssertEqual(Double(model.boundingBox.minBounds.y),-room.displayFloorSlabThickness,accuracy:0.001)
            XCTAssertGreaterThan(Double(model.boundingBox.maxBounds.y),5)
        }
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true).appendingPathComponent("native-model-delivery")
            try FileManager.default.createDirectory(at:folder.deletingLastPathComponent(),withIntermediateDirectories:true)
            try FileManager.default.copyItem(at:bundle,to:folder)
        }
        #endif
    }
}


extension ProjectLayoutExporterTests {
    func testAcceptedLayoutSnapshotCannotOverwriteSameNamedFloorJSON() throws {
        #if os(macOS)
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Accepted-Layout",order:0,elevation:0,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:4,floors:[floor],unresolved:[])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let zip = root.appendingPathComponent("json.zip")
        try ProjectLayoutExporter.writeCustom(revision,projectName:"Villa",locale:Locale(identifier:"en"),unit:.meters,groupByFormatFolder:true,items:[.json],to:zip)
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        process.arguments = ["-q",zip.path,"-d",root.path]
        try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        let bundle = root.appendingPathComponent("Villa")
        let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:Data(contentsOf:bundle.appendingPathComponent("manifest.json")))
        let floorPath = try XCTUnwrap(manifest.floors.first?.files.first)
        XCTAssertEqual(floorPath,"JSON/Accepted-Layout-2.json")
        XCTAssertEqual(try JSONDecoder().decode(ProjectLayoutRevision.Floor.self,from:Data(contentsOf:bundle.appendingPathComponent(floorPath))),floor)
        XCTAssertEqual(try JSONDecoder().decode(ProjectLayoutRevision.self,from:Data(contentsOf:bundle.appendingPathComponent("JSON/accepted-layout.json"))),revision)
        XCTAssertEqual(Set(manifest.files).count,manifest.files.count)
        #endif
    }
}


extension ProjectLayoutExporterTests {
    func testModelOnlySourceMeshesRetainExactRevisionRegistrationsAndBytes() throws {
        #if os(macOS)
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let sourceBytes = MeshWriters.obj(PlanMeshBuilder().build(House(room:room)),name:"Original session mesh")
        let ref = ProjectReference(kind:.room,itemID:room.id,library:"local")
        let pose = Transform2D(translation:.init(x:10,y:20),rotation:Double.pi/6)
        room.transform = pose
        let matches:[RoomFeatureAlignment.Match] = [.init(local:.zero,floor:pose.apply(.zero)),.init(local:.init(x:2,y:0),floor:pose.apply(.init(x:2,y:0)))]
        let solved = try RoomFeatureAlignment.solve(matches)
        let registration = RoomFeatureAlignment.Record(source:ref,roomIDs:[room.id],matches:matches,transform:solved.transform,maximumResidual:solved.maximumResidual)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Upper",order:1,elevation:3,house:House(room:room),sources:[ref],roomRegistrations:[registration])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:8,floors:[floor],unresolved:[])
        let mesh = ProjectSourceMeshes.Mesh(source:ref,roomID:room.id,name:"Original",fileExtension:"obj",data:sourceBytes)
        let snapshot = ProjectSourceMeshes.Snapshot(meshes:[mesh,mesh])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let choices:[(Bool,Set<ProjectLayoutExporter.ExportItem>,String)] = [
            (true,[.obj],"Evidence/accepted-layout.json"),
            (true,[.obj,.json],"JSON/accepted-layout.json"),
            (false,[.obj],"accepted-layout.json")]
        for (index,choice) in choices.enumerated() {
            let (grouped,items,layoutPath) = choice
            let zip = root.appendingPathComponent("delivery-\(index).zip"),out = root.appendingPathComponent("out-\(index)")
            try ProjectLayoutExporter.writeCustom(revision,projectName:"Villa",locale:Locale(identifier:"en"),unit:.meters,groupByFormatFolder:grouped,items:items,sourceMeshes:snapshot,to:zip)
            let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
            process.arguments = ["-q",zip.path,"-d",out.path]
            try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
            let bundle = out.appendingPathComponent("Villa")
            let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:Data(contentsOf:bundle.appendingPathComponent("manifest.json")))
            XCTAssertEqual(manifest.files.filter { $0.hasSuffix("accepted-layout.json") },[layoutPath])
            let retained = try JSONDecoder().decode(ProjectLayoutRevision.self,from:Data(contentsOf:bundle.appendingPathComponent(layoutPath)))
            XCTAssertEqual(retained,revision)
            XCTAssertEqual(retained.floors[0].roomRegistrations,[registration])
            let records = try XCTUnwrap(manifest.sourceMeshes)
            XCTAssertEqual(records.count,2)
            XCTAssertEqual(Set(records.map(\.path)).count,1)
            for record in records {
                XCTAssertEqual(record.source,ref);XCTAssertEqual(record.roomID,room.id)
                XCTAssertTrue(record.coordinates.contains(layoutPath))
                XCTAssertTrue(record.coordinates.contains("Not transformed"))
                XCTAssertEqual(record.sha256,ExportChecksum.digest(sourceBytes))
                XCTAssertEqual(try Data(contentsOf:bundle.appendingPathComponent(record.path)),sourceBytes)
            }
        }
        #endif
    }

    func testUnrelatedSourceMeshCannotPublishOrReplaceDelivery() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let unrelated = ProjectReference(kind:.room,itemID:UUID(),library:"local")
        let mesh = ProjectSourceMeshes.Mesh(source:unrelated,roomID:nil,name:"Other project",fileExtension:"obj",data:Data("unrelated".utf8))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let destination = root.appendingPathComponent("existing.zip"),original = Data("existing delivery".utf8)
        try original.write(to:destination)
        XCTAssertThrowsError(try ProjectLayoutExporter.writeCustom(revision,projectName:"Villa",locale:Locale(identifier:"en"),unit:.meters,groupByFormatFolder:true,items:[.json],sourceMeshes:.init(meshes:[mesh]),to:destination))
        XCTAssertEqual(try Data(contentsOf:destination),original)
    }
}


extension ProjectLayoutExporterTests {
    func testUSDCOnlyIncludesMatchingLayoutJSONWithoutSourceMeshes() throws {
        #if os(macOS)
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:2,elevation:6,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:9,floors:[floor],unresolved:["Physical validation pending"])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let zip = root.appendingPathComponent("usdc.zip")
        try ProjectLayoutExporter.writeCustom(revision,projectName:"Villa",locale:Locale(identifier:"en"),unit:.meters,groupByFormatFolder:true,items:[.usdc],to:zip)
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        process.arguments = ["-q",zip.path,"-d",root.path]
        try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        let bundle = root.appendingPathComponent("Villa")
        let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:Data(contentsOf:bundle.appendingPathComponent("manifest.json")))
        XCTAssertTrue(manifest.files.contains("Evidence/accepted-layout.json"))
        XCTAssertTrue(manifest.files.contains("USDC/Villa.usdc"))
        XCTAssertEqual(manifest.floors[0].files,["USDC/Attic.usdc"])
        XCTAssertFalse(FileManager.default.fileExists(atPath:bundle.appendingPathComponent("USDZ").path))
        XCTAssertEqual(try JSONDecoder().decode(ProjectLayoutRevision.self,from:Data(contentsOf:bundle.appendingPathComponent("Evidence/accepted-layout.json"))),revision)
        #endif
    }
}
