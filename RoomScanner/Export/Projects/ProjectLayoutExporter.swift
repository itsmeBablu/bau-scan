import Foundation

/// All writers consume this immutable accepted snapshot; never reload capture
/// files between formats, so an edit during export cannot mix revisions.
enum ProjectLayoutExporter {
    enum ExportItem: String, CaseIterable, Identifiable, Hashable, Codable {
        case pdf = "PDF"
        case png = "PNG"
        case svg = "SVG"
        case dxf = "DXF"
        case usdz = "USDZ"
        case usdc = "USDC"
        case obj = "OBJ"
        case ifc = "IFC (Revit)"
        case json = "JSON"
        case reports = "PDF reports"
        case photos = "Photos · room folders"
        var id: String { rawValue }
        var isFloorContent: Bool { self != .photos }
        enum Group: String, CaseIterable, Identifiable {
            case quick, twoD, threeD, reports
            var id: String { rawValue }
            var titleKey: String {
                switch self {
                case .quick: return "Images & BIM"
                case .twoD: return "2D plan"
                case .threeD: return "3D model & data"
                case .reports: return "Reports"
                }
            }
        }
        var group: Group {
            switch self {
            case .ifc, .photos: return .quick
            case .pdf, .png, .svg, .dxf: return .twoD
            case .usdz, .usdc, .obj, .json: return .threeD
            case .reports: return .reports
            }
        }
        var folderName: String {
            switch self {
            case .pdf: return "PDF"
            case .png: return "PNG"
            case .svg: return "SVG"
            case .dxf: return "DXF"
            case .usdz: return "USDZ"
            case .usdc: return "USDC"
            case .obj: return "OBJ"
            case .ifc: return "IFC"
            case .json: return "JSON"
            case .reports: return "Reports"
            case .photos: return "Photos"
            }
        }
        var systemImage: String {
            switch self {
            case .pdf: return "doc.richtext"
            case .png: return "photo"
            case .svg: return "pencil.and.outline"
            case .dxf: return "ruler"
            case .usdz, .usdc: return "cube.transparent"
            case .obj: return "square.stack.3d.up"
            case .ifc: return "building.2"
            case .json: return "curlybraces"
            case .reports: return "doc.text"
            case .photos: return "photo.on.rectangle.angled"
            }
        }
    }

    enum QuickPreset: String, CaseIterable, Identifiable {
        case allLayouts = "All formats"
        case allPDFs = "All PDFs"
        case pdfDXF = "PDF + DXF"
        case allUSDZ = "All USDZ"
        case allOBJ = "All OBJ"
        case jsonUSDZ = "JSON + USDZ"
        case photos = "Photos by room"
        var id: String { rawValue }
        var items: Set<ExportItem> {
            switch self {
            case .allLayouts: return [.pdf,.png,.svg,.dxf,.usdz,.usdc,.obj,.ifc,.json,.reports]
            case .allPDFs: return [.pdf]
            case .pdfDXF: return [.pdf,.dxf]
            case .allUSDZ: return [.usdz]
            case .allOBJ: return [.obj]
            case .jsonUSDZ: return [.json,.usdz]
            case .photos: return [.photos]
            }
        }
    }

    enum Selection:String,CaseIterable,Identifiable {
        case everything = "All layouts and reports",pdf = "All PDFs",jsonUSDZ = "All JSON + USDZ",cad = "All CAD layouts · DXF",reports = "All reports"
        var id:String { rawValue }
        var formats:[ExportFormat] { switch self { case .everything:return [.pdf,.dxf,.obj,.json];case .pdf:return [.pdf];case .jsonUSDZ:return [.json];case .cad:return [.dxf];case .reports:return [] } }
        var models:Bool { self == .everything || self == .jsonUSDZ }
        var report:Bool { self == .everything || self == .reports || self == .pdf }
        var items: Set<ExportItem> {
            switch self {
            case .everything: return [.pdf,.reports,.usdz,.usdc,.obj,.dxf,.ifc,.json]
            case .pdf: return [.pdf,.reports]
            case .jsonUSDZ: return [.json,.usdz]
            case .cad: return [.dxf]
            case .reports: return [.reports]
            }
        }
    }

    struct PhotoBundle {
        var project: RenovationProject
        var entries: [ProjectLibraryEntry]
        var organization: [String: ScanOrganization]
    }

    struct Manifest:Codable {
        var projectID:UUID
        var projectName:String
        var revision:Int
        var units:String
        var floors:[FloorRecord]
        var unresolved:[String]
        var formatLimitations:[String:String] = [:]
        var drawingUnits:String? = nil
        var files:[String] = []
        var savedReports:[SavedReportRecord]? = nil
        var sourceMeshes:[SourceMeshRecord]? = nil
        var photos:[SurveyPhotoArchiveWriter.Entry]? = nil
        var isAcceptedLayout:Bool? = nil
    }
    struct SourceMeshRecord:Codable { var path:String;var source:ProjectReference;var roomID:UUID?;var sha256:String;var coordinates:String;var validationStatus:String }
    struct SavedReportRecord:Codable { var path:String;var sha256:String;var requestID:String?;var historical:Bool }
    struct FloorRecord:Codable {
        var id:UUID
        var name:String
        var order:Int
        var elevation:Double?
        var files:[String]
        var areas:ProjectLayoutRevision.Floor.Areas? = nil
    }

    static func write(_ revision:ProjectLayoutRevision,projectName:String,locale:Locale,unit:MeasurementUnit,preset:ProjectSheetPreset = .init(),includeSections:Bool = true,sectionCuts:[UUID:[Segment2D]] = [:],floorFolders:Bool = false,selection:Selection = .everything,savedReports:[SavedProjectReports.Report] = [],sourceMeshes:ProjectSourceMeshes.Snapshot? = nil,measurementEvidence:ElementMeasurement.Document? = nil,to destination:URL) throws {
        try writeCustom(
            revision,
            projectName:projectName,
            locale:locale,
            unit:unit,
            preset:preset,
            includeSections:includeSections,
            sectionCuts:sectionCuts,
            floorFolders:floorFolders,
            items:selection.items,
            acceptedRevision:true,
            includeCombinedRootUSDAndIFC:selection == .everything,
            savedReports:savedReports,
            sourceMeshes:sourceMeshes,
            measurementEvidence:measurementEvidence,
            photoBundle:nil,
            to:destination
        )
    }

    /// Unified multi-format & per-room photo bundle writer; produces one consistent ZIP snapshot.
    static func writeCustom(
        _ revision:ProjectLayoutRevision?,
        projectName:String,
        locale:Locale,
        unit:MeasurementUnit,
        preset:ProjectSheetPreset = .init(),
        includeSections:Bool = true,
        sectionCuts:[UUID:[Segment2D]] = [:],
        floorFolders:Bool = true,
        groupByFormatFolder:Bool = false,
        items:Set<ExportItem>,
        acceptedRevision:Bool = true,
        includeCombinedRootUSDAndIFC:Bool = true,
        savedReports:[SavedProjectReports.Report] = [],
        sourceMeshes:ProjectSourceMeshes.Snapshot? = nil,
        measurementEvidence:ElementMeasurement.Document? = nil,
        photoBundle:PhotoBundle? = nil,
        to destination:URL
    ) throws {
        guard !items.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
        let needsFloors = items.contains(where:\.isFloorContent)
        if needsFloors {
            guard let revision, !revision.floors.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
            try revision.validate()
            if revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) {
                guard let measurementEvidence else { throw ElementDimensionOverride.Failure.invalid }
                try ElementDimensionOverride.validateEvidence(revision,document:measurementEvidence)
            }
        }
        if items.contains(.pdf),includeSections {
            let ids = Set(revision?.floors.map(\.id) ?? [])
            guard Set(sectionCuts.keys).isSubset(of:ids),sectionCuts.values.allSatisfy({cuts in
                (1...8).contains(cuts.count) && cuts.allSatisfy {cut in
                    cut.length.isFinite && cut.length>0.001 && [cut.start.x,cut.start.y,cut.end.x,cut.end.y].allSatisfy(\.isFinite)
                }
            }) else { throw CocoaError(.fileWriteInvalidFileName) }
        }
        if items.contains(.photos) {
            guard photoBundle != nil else { throw CocoaError(.fileNoSuchFile) }
        }

        let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        defer { try? FileManager.default.removeItem(at:staging) }
        let root = staging.appendingPathComponent(ArchivePath.component(projectName,fallback:"Project"),isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)

        let projectID = revision?.projectID ?? photoBundle?.project.id ?? UUID()
        var manifest = Manifest(
            projectID:projectID,
            projectName:projectName,
            revision:revision?.revision ?? 1,
            units:"metres (model geometry)",
            floors:[],
            unresolved:revision?.unresolved ?? []
        )
        manifest.drawingUnits = unit.rawValue
        manifest.isAcceptedLayout = needsFloors ? acceptedRevision : nil
        var revisionSnapshotPath:String?

        if needsFloors, let revision {
            if !floorFolders && !groupByFormatFolder {
                try FileManager.default.createDirectory(at:root.appendingPathComponent("Layouts",isDirectory:true),withIntermediateDirectories:true)
            }
            if (items.contains(.usdz) || items.contains(.usdc)) && !ProjectUSDCExporter.usesNativeMaterialSchemaWriter {
                manifest.formatLimitations["usdMaterials"] = "Direct scene writer material/schema conformance is unverified. Earlier native writer output failed material-binding checks; run usdchecker on this delivery before relying on material interoperability."
            }
            if items.contains(.dxf) || items.contains(.pdf) || items.count > 1 {
                manifest.formatLimitations["dwg"] = "Unavailable: no verified native writer. Select DXF for CAD exchange."
            }
            if items.contains(.ifc), revision.floors.contains(where:{ $0.envelope != nil }) {
                manifest.formatLimitations["ifc"] = "Attic geometry represents observed interior surfaces. Roof slabs and confirmed roof-window relationships are semantic; structural thickness and exterior roof construction remain unknown."
            }
            for floor in revision.floors { manifest.unresolved += ProjectFloorReview.messages(floor) }

            var used = Set<String>()
            // The accepted revision has a stable JSON entry point. A floor with
            // that name must receive a suffix rather than overwrite its snapshot.
            if groupByFormatFolder && items.contains(.json) {
                _ = ArchivePath.unique("accepted-layout",used:&used)
            }
            var exportFormats:[ExportFormat] = []
            if items.contains(.pdf) { exportFormats.append(.pdf) }
            if items.contains(.png) { exportFormats.append(.png) }
            if items.contains(.svg) { exportFormats.append(.svg) }
            if items.contains(.dxf) { exportFormats.append(.dxf) }
            if items.contains(.obj) { exportFormats.append(.obj) }
            if items.contains(.json) { exportFormats.append(.json) }

            func targetDirectoryAndRelative(for folderName:String, defaultRelative:String) throws -> (URL,String) {
                let rel = groupByFormatFolder ? folderName : defaultRelative
                let dir = root.appendingPathComponent(rel,isDirectory:true)
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                return (dir,rel)
            }

            manifest.files = ["manifest.json"]
            for floor in revision.floors.sorted(by:{ $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }) {
                try Task.checkCancellation()
                let stemBase = groupByFormatFolder
                    ? ArchivePath.component(floor.name,fallback:StoryNaming.localizedName(for:floor.order,locale:locale))
                    : String(format:"%02d",floor.order)+"_"+ArchivePath.component(floor.name)
                let stem = ArchivePath.unique(stemBase,used:&used)
                let defaultRelative = floorFolders ? "Floors/"+stem : "Layouts"
                var house = floor.architecturalHouse; house.name = floor.name
                var files:[String] = []
                for format in exportFormats {
                    let formatFolder:String
                    switch format {
                    case .pdf: formatFolder = "PDF"
                    case .png: formatFolder = "PNG"
                    case .svg: formatFolder = "SVG"
                    case .dxf: formatFolder = "DXF"
                    case .obj: formatFolder = "OBJ"
                    default: formatFolder = "JSON"
                    }
                    let (dir,rel) = try targetDirectoryAndRelative(for:formatFolder,defaultRelative:defaultRelative)
                    let filename = stem+"."+format.fileExtension
                    let data:Data
                    if format == .pdf {
                        var sheet = revision; sheet.floors = [floor]; sheet.stairLinks = nil
                        data = try ProjectDrawingSet.pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit,includeSections:includeSections,sectionCuts:sectionCuts)
                    } else if format == .png {
                        data = try ProjectDrawingSet.png(revision,floorID:floor.id,projectName:projectName,preset:preset,locale:locale,unit:unit)
                    } else if format == .svg {
                        data = SVGExporter(locale:locale,unit:unit).data(for:house,architecturalFeatures:floor.architecturalFeatures ?? [],roofWindows:floor.inclinedOpenings ?? [])
                    } else if format == .dxf {
                        let localDXF = DXFExporter(locale:locale,unit:unit).dxf(for:house,architecturalFeatures:floor.architecturalFeatures ?? [],roofWindows:floor.inclinedOpenings ?? [])
                        data = DXFTextEncoding.data(try DXFFloorElevation.applying(floor.elevation,to:localDXF))
                    } else if format == .obj {
                        data = try ProjectOBJExporter.data(floor,projectName:floor.name)
                    } else {
                        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
                        data = try encoder.encode(floor)
                    }
                    try data.write(to:dir.appendingPathComponent(filename),options:.atomic)
                    files.append(rel+"/"+filename)
                }
                if items.contains(.ifc) {
                    var options = RevitExportOptions(); options.includeMEP = false
                    if let elevation = floor.elevation { for story in house.stories { options.storeyElevations[story.index] = elevation } }
                    let (dir,rel) = try targetDirectoryAndRelative(for:"IFC",defaultRelative:defaultRelative)
                    let ifcName = stem+".ifc"
                    var singleFloor = revision; singleFloor.floors = [floor]; singleFloor.stairLinks = nil
                    try RevitIFCExporter.export(projectLayout:singleFloor,projectName:projectName,options:options).write(to:dir.appendingPathComponent(ifcName),options:.atomic)
                    files.append(rel+"/"+ifcName)
                }
                for model in [ExportItem.usdz,.usdc] where items.contains(model) {
                    let (dir,rel) = try targetDirectoryAndRelative(for:model.folderName,defaultRelative:defaultRelative)
                    var single = revision; single.floors = [floor]; single.stairLinks = nil
                    let filename = stem+"."+model.rawValue.lowercased()
                    try ProjectUSDCExporter.write(single,to:dir.appendingPathComponent(filename))
                    files.append(rel+"/"+filename)
                }
                if items.contains(.reports) {
                    let (dir,rel) = try targetDirectoryAndRelative(for:"Reports",defaultRelative:defaultRelative)
                    let reportName = groupByFormatFolder ? stem+".pdf" : stem+"-Report.pdf"
                    let details = [
                        AppLanguage.text("Observed floor area",locale:locale)+": "+MeasurementFormat.squareMeters(floor.areas.observedFloorArea,locale:locale),
                        AppLanguage.text("Confirmed stair void area",locale:locale)+": "+MeasurementFormat.squareMeters(floor.areas.confirmedStairVoidArea,locale:locale),
                        AppLanguage.text("Net floor area",locale:locale)+": "+MeasurementFormat.squareMeters(floor.areas.netFloorArea,locale:locale)
                    ]+RegistrationQuality.lines(floor,locale:locale)+RegistrationQuality.lengthLines(floor,locale:locale)+ProjectQuantitiesCSV.observedVolumeLines(floor,locale:locale)
                    let report = ProjectReport(
                        name:projectName+" — "+floor.name,
                        generatedAt:Date(),
                        notes:acceptedRevision ? "Accepted layout revision \(revision.revision)" : "Derived from saved scans (not an accepted layout revision)",
                        scans:[.init(title:floor.name,house:house,detailLines:details,architecturalFeatures:floor.architecturalFeatures ?? [],roofWindows:floor.inclinedOpenings ?? [],drawingNotice:ProjectFloorReview.drawingNotice(floor,locale:locale))],
                        photos:[],
                        unresolved:revision.unresolved+ProjectFloorReview.messages(floor)
                    )
                    try ProjectReportRenderer.pdf(report,locale:locale,unit:unit,includePhotos:false).write(to:dir.appendingPathComponent(reportName),options:.atomic)
                    files.append(rel+"/"+reportName)
                }
                if groupByFormatFolder { manifest.files += files }
                manifest.floors.append(.init(id:floor.id,name:floor.name,order:floor.order,elevation:floor.elevation,files:files,areas:floor.areas))
            }

            // Raw meshes keep scan/session coordinates. Even a model-only
            // bundle needs the exact revision containing their registrations.
            let needsEvidenceSnapshot = items.contains(.usdc) || !(sourceMeshes?.meshes.isEmpty ?? true)
                || revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty})
            if !groupByFormatFolder || items.contains(.json) || needsEvidenceSnapshot {
                let rel = !groupByFormatFolder ? "accepted-layout.json"
                    : items.contains(.json) ? "JSON/accepted-layout.json" : "Evidence/accepted-layout.json"
                let file = root.appendingPathComponent(rel)
                try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
                let encoder = JSONEncoder();encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
                let data = try encoder.encode(revision)
                guard data.count <= 64*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
                try data.write(to:file,options:.atomic)
                manifest.files.append(rel);revisionSnapshotPath = rel
            }
            if let sourceMeshes {
                let allowedSources = Set(revision.floors.flatMap(\.sources)+revision.floors.compactMap { $0.envelopeRegistration?.source })
                let directory = root.appendingPathComponent("SourceMeshes",isDirectory:true)
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                var paths:[String:String] = [:], names = Set<String>(), total = 0
                for mesh in sourceMeshes.meshes {
                    try Task.checkCancellation()
                    guard ["usdz","obj"].contains(mesh.fileExtension),allowedSources.contains(mesh.source),let snapshotPath = revisionSnapshotPath else { throw CocoaError(.fileReadCorruptFile) }
                    total += mesh.data.count
                    guard mesh.data.count <= 128*1_048_576, total <= 256*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
                    let digest = ExportChecksum.digest(mesh.data), key = mesh.fileExtension+digest
                    let path:String
                    if let existing = paths[key] { path = existing }
                    else {
                        let filename = ArchivePath.unique(ArchivePath.component(mesh.name),used:&names)+"."+mesh.fileExtension
                        path = "SourceMeshes/"+filename
                        try mesh.data.write(to:directory.appendingPathComponent(filename),options:.atomic)
                        paths[key] = path; manifest.files.append(path)
                    }
                    if manifest.sourceMeshes == nil { manifest.sourceMeshes = [] }
                    manifest.sourceMeshes?.append(.init(path:path,source:mesh.source,roomID:mesh.roomID,sha256:digest,coordinates:"Original scan/session coordinates, metres, Y up. Not transformed into the layout; consult available source registrations in "+snapshotPath+". Missing registrations remain unresolved.",validationStatus:"device validation pending"))
                }
                manifest.unresolved += sourceMeshes.unavailable
            }
            func combinedFilename(_ base:String,extension ext:String,in directory:URL) throws -> String {
                var names = Set<String>()
                // ArchivePath uses normalized, case-insensitive collision keys.
                let existing = try FileManager.default.contentsOfDirectory(atPath:directory.path)
                for file in existing where (file as NSString).pathExtension.lowercased() == ext.lowercased() {
                    _ = ArchivePath.unique((file as NSString).deletingPathExtension,used:&names)
                }
                return ArchivePath.unique(base,used:&names)+"."+ext
            }
            if includeCombinedRootUSDAndIFC {
                if items.contains(.obj) {
                    let dir = groupByFormatFolder ? root.appendingPathComponent("OBJ",isDirectory:true) : root
                    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                    let name = try combinedFilename(ArchivePath.component(projectName)+"-Building",extension:"obj",in:dir)
                    try ProjectOBJExporter.data(revision,projectName:projectName).write(to:dir.appendingPathComponent(name),options:.atomic)
                    manifest.files.append(groupByFormatFolder ? "OBJ/"+name : name)
                }
                for model in [ExportItem.usdz,.usdc] where items.contains(model) {
                    let dir = groupByFormatFolder ? root.appendingPathComponent(model.folderName,isDirectory:true) : root
                    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                    let base = ArchivePath.component(projectName)+(model == .usdz ? "-Building" : "")
                    let name = try combinedFilename(base,extension:model.rawValue.lowercased(),in:dir)
                    let rel = groupByFormatFolder ? model.folderName+"/"+name : name
                    try ProjectUSDCExporter.write(revision,to:dir.appendingPathComponent(name))
                    manifest.files.append(rel)
                }
                if items.contains(.ifc) {
                    let dir = groupByFormatFolder ? root.appendingPathComponent("IFC",isDirectory:true) : root
                    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                    let name = try combinedFilename(ArchivePath.component(projectName),extension:"ifc",in:dir)
                    let rel = groupByFormatFolder ? "IFC/"+name : name
                    try RevitIFCExporter.export(projectLayout:revision,projectName:projectName).write(to:dir.appendingPathComponent(name),options:.atomic)
                    manifest.files.append(rel)
                }
            }
            if items.contains(.pdf) {
                let dir = groupByFormatFolder ? root.appendingPathComponent("PDF",isDirectory:true) : root
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                let name = try combinedFilename(ArchivePath.component(projectName)+"-Drawings",extension:"pdf",in:dir)
                let rel = groupByFormatFolder ? "PDF/"+name : name
                try ProjectDrawingSet.pdf(revision,projectName:projectName,preset:preset,locale:locale,unit:unit,includeSections:includeSections,sectionCuts:sectionCuts).write(to:dir.appendingPathComponent(name),options:.atomic)
                manifest.files.append(rel)
            }
            if items.contains(.reports) && !savedReports.isEmpty {
                let directory = root.appendingPathComponent("Reports/Saved",isDirectory:true)
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                var names = Set<String>(), hashes = Set<String>()
                for report in savedReports {
                    guard ExportChecksum.digest(report.data) == report.sha256 else { throw CocoaError(.fileReadCorruptFile) }
                    guard hashes.insert(report.sha256).inserted else { continue }
                    let name = ArchivePath.unique(ArchivePath.component(report.name),used:&names)+".pdf"
                    try report.data.write(to:directory.appendingPathComponent(name),options:.atomic)
                    let path = "Reports/Saved/"+name
                    manifest.files.append(path)
                    if manifest.savedReports == nil { manifest.savedReports = [] }
                    manifest.savedReports?.append(.init(path:path,sha256:report.sha256,requestID:report.requestID,historical:true))
                }
            }
        } else {
            manifest.files = ["manifest.json"]
        }

        if needsFloors,let revision,revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}),let measurementEvidence {
            let folder = root.appendingPathComponent("Evidence",isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try ProjectPayload.encode(measurementEvidence).write(to:folder.appendingPathComponent("element-measurements.json"),options:.atomic)
            guard let layoutPath = revisionSnapshotPath else { throw ElementDimensionOverride.Failure.invalid }
            let notice = "Field-dimension associations in "+layoutPath+" reference element-measurements.json. Original target snapshots and repeats are retained; physical accuracy remains unknown. Older app versions may omit this companion or optional override fields on resave."
            try Data(notice.utf8).write(to:folder.appendingPathComponent("README.txt"),options:.atomic)
            manifest.files += ["Evidence/element-measurements.json","Evidence/README.txt"]
            for record in revision.floors.flatMap({$0.elementDimensionOverrides ?? []}) {
                if let reason = measurementEvidence.observations.first(where:{$0.id == record.observationID})?.unresolvedReason {
                    manifest.unresolved.append("Field-dimension evidence "+record.observationID.uuidString+": "+reason)
                }
            }
        }

        if items.contains(.photos), let photoBundle {
            let readmePath = needsFloors ? "Photos/README.txt" : "README.txt"
            let written = try SurveyPhotoArchiveWriter.writeProjectPhotos(
                project:photoBundle.project,
                entries:photoBundle.entries,
                locale:locale,
                organization:photoBundle.organization,
                in:root,
                readmeRelativePath:readmePath
            )
            manifest.photos = written
            manifest.files += written.map(\.imageFile)+["photo-index.json",readmePath]
        }

        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        try encoder.encode(manifest).write(to:root.appendingPathComponent("manifest.json"),options:.atomic)
        try ArchiveExporter.zip(directory:root,to:destination)
    }

    /// Builds an unaccepted floor revision directly from saved House/Room scans so
    /// per-floor exports still work cleanly before Project Layout alignment.
    static func fallbackRevisionFromSavedScans(
        project:RenovationProject,
        entries:[ProjectLibraryEntry],
        organization:[String:ScanOrganization],
        locale:Locale
    ) throws -> ProjectLayoutRevision {
        var floors:[ProjectLayoutRevision.Floor] = []
        let floorNames = project.details?.floorNames ?? [:]
        for reference in project.references where reference.kind == .house || reference.kind == .room {
            guard let entry = entries.first(where:{ $0.reference == reference }) else { continue }
            let house:House
            if reference.kind == .house { house = try HousePackage.readHouse(from:entry.url) }
            else { house = House(room:try RoomPackage.readPlan(from:entry.url)) }
            let org = organization[reference.id]
            for story in house.stories {
                let order = org?.storyLevels?[story.index] ?? org?.level ?? story.index
                let levelLabel = floorNames[order] ?? StoryNaming.localizedName(for:order,locale:locale)
                let cleanTitle = cleanFloorTitle(entry:entry,organization:org,levelLabel:levelLabel,floorNames:floorNames,order:order,totalStories:house.stories.count,locale:locale)
                let singleStory = House(id:house.id,name:cleanTitle,stories:[story])
                floors.append(.init(
                    id:ArchitecturalEdgeCoverage.identity(surface:reference.itemID,index:story.index+10_000),
                    name:cleanTitle,
                    order:order,
                    elevation:story.floorElevation,
                    house:singleStory,
                    sources:[reference]
                ))
            }
        }
        guard !floors.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        floors.sort { $0.order == $1.order ? $0.name < $1.name : $0.order < $1.order }
        return ProjectLayoutRevision(
            projectID:project.id,
            revision:1,
            floors:floors,
            unresolved:["Exported from saved scans without an accepted Project Layout revision."]
        )
    }

    private static func isGenericScanName(_ raw:String) -> Bool {
        let lower = raw.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        if lower.isEmpty { return true }
        let prefixes = ["whole home","whole house","gesamte wohnung","gesamtes haus","floor layout","grundriss"]
        return prefixes.contains { lower == $0 || lower.hasPrefix($0+" ") }
    }

    private static func cleanFloorTitle(entry:ProjectLibraryEntry,organization:ScanOrganization?,levelLabel:String,floorNames:[Int:String],order:Int,totalStories:Int,locale:Locale) -> String {
        if let custom = organization?.layoutName?.trimmingCharacters(in:.whitespacesAndNewlines), !custom.isEmpty {
            return totalStories > 1 ? "\(custom) · \(levelLabel)" : custom
        }
        if let explicitFloorName = floorNames[order], !explicitFloorName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            return explicitFloorName
        }
        let rawTitle = entry.title.trimmingCharacters(in:.whitespacesAndNewlines)
        if isGenericScanName(rawTitle) {
            return (totalStories == 1 ? organization?.displayName(locale:locale) : nil) ?? levelLabel
        }
        return totalStories > 1 ? "\(rawTitle) · \(levelLabel)" : rawTitle
    }
}
