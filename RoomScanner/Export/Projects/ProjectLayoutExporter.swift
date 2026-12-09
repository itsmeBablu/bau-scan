import Foundation

/// All writers consume this immutable accepted snapshot; never reload capture
/// files between formats, so an edit during export cannot mix revisions.
enum ProjectLayoutExporter {
    enum Selection:String,CaseIterable,Identifiable {
        case everything = "All layouts and reports",pdf = "All PDFs",jsonUSDZ = "All JSON + USDZ",cad = "All CAD layouts · DXF",reports = "All reports"
        var id:String { rawValue }
        var formats:[ExportFormat] { switch self { case .everything:return [.pdf,.dxf,.obj,.json];case .pdf:return [.pdf];case .jsonUSDZ:return [.json];case .cad:return [.dxf];case .reports:return [] } }
        var models:Bool { self == .everything || self == .jsonUSDZ }
        var report:Bool { self == .everything || self == .reports || self == .pdf }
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
    }
    struct SavedReportRecord:Codable { var path:String;var sha256:String;var requestID:String?;var historical:Bool }
    struct FloorRecord:Codable {
        var id:UUID
        var name:String
        var order:Int
        var elevation:Double?
        var files:[String]
        var areas:ProjectLayoutRevision.Floor.Areas? = nil
    }
    static func write(_ revision:ProjectLayoutRevision,projectName:String,locale:Locale,unit:MeasurementUnit,preset:ProjectSheetPreset = .init(),floorFolders:Bool = false,selection:Selection = .everything,savedReports:[SavedProjectReports.Report] = [],to destination:URL) throws {
        try revision.validate()
        guard !revision.floors.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        defer { try? FileManager.default.removeItem(at:staging) }
        let root = staging.appendingPathComponent(ArchivePath.component(projectName,fallback:"Project"),isDirectory:true)
        let layouts = root.appendingPathComponent("Layouts",isDirectory:true)
        try FileManager.default.createDirectory(at:layouts,withIntermediateDirectories:true)
        var manifest = Manifest(projectID:revision.projectID,projectName:projectName,revision:revision.revision,units:"metres (model geometry)",floors:[],unresolved:revision.unresolved)
        manifest.drawingUnits = unit.rawValue
        manifest.formatLimitations["usdMaterials"] = "Native writer output is readable and metre-scaled, but the independent USD validator reports missing material-binding API metadata. Full material/schema conformance remains unverified."

        manifest.formatLimitations["dwg"] = "Unavailable: no verified native writer. DXF is supplied."
        if revision.floors.contains(where:{ $0.envelope != nil }) {
            manifest.formatLimitations["ifc"] = "Attic geometry represents observed interior surfaces. Roof slabs and confirmed roof-window relationships are semantic; structural thickness and exterior roof construction remain unknown."
        }
        for floor in revision.floors {
            for conflict in LayoutMeasurementResolution.lengthConflicts(floor) {
                manifest.unresolved.append(floor.name+": wall "+conflict.measurement.wallID.uuidString+" geometry differs from locked field length by "+String(format:"%.3f",locale:Locale(identifier:"en_US_POSIX"),conflict.difference)+" m")
            }
            let confirmedIDs = Set((floor.inclinedOpenings ?? []).map(\.id))
            for window in floor.observedRoofWindows ?? [] where !confirmedIDs.contains(window.id) { manifest.unresolved.append(floor.name+": roof-window corners need confirmation "+window.id.uuidString) }
            if floor.elevation == nil { manifest.unresolved.append(floor.name+": building elevation unknown; models retain a local floor datum") }
            for feature in floor.architecturalFeatures ?? [] where feature.kind == .unresolved { manifest.unresolved.append(floor.name+": unresolved architectural feature "+feature.id.uuidString) }
        }
        var used = Set<String>(),service = ExportService()
        service.locale = locale;service.unit = unit
        for floor in revision.floors.sorted(by:{ $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }) {
            let stem = ArchivePath.unique(String(format:"%02d",floor.order)+"_"+ArchivePath.component(floor.name),used:&used)
            let relative = floorFolders ? "Floors/"+stem : "Layouts"
            let floorDirectory = root.appendingPathComponent(relative,isDirectory:true)
            try FileManager.default.createDirectory(at:floorDirectory,withIntermediateDirectories:true)
            var house = floor.architecturalHouse;house.name = floor.name
            let formats = selection.formats
            var files:[String] = []
            for format in formats {
                let filename = stem+"."+format.fileExtension
                let data:Data
                if format == .pdf {
                    var sheet = revision;sheet.floors = [floor];sheet.stairLinks = nil
                    data = try ProjectDrawingSet.pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit)
                } else if format == .dxf {
                    let localDXF = DXFExporter(locale:locale,unit:unit).dxf(for:house,architecturalFeatures:floor.architecturalFeatures ?? [],roofWindows:floor.inclinedOpenings ?? [])
                    data = DXFTextEncoding.data(try DXFFloorElevation.applying(floor.elevation,to:localDXF))
                } else if format == .obj {
                    var mesh = PlanMeshBuilder().traceable(house,floorID:floor.id,floorName:floor.name)
                    if let elevation = floor.elevation { for i in mesh.positions.indices { mesh.positions[i].y += Float(elevation) } }
                    data = MeshWriters.obj(mesh,name:projectName+" — "+floor.name)
                } else if format == .json {
                    let encoder = JSONEncoder();encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
                    data = try encoder.encode(floor)
                } else { data = try service.data(for:house,format:format,title:projectName+" — "+floor.name) }
                try data.write(to:floorDirectory.appendingPathComponent(filename),options:.atomic)
                files.append(relative+"/"+filename)
            }
            if selection == .everything,let envelope = floor.envelope {
                let filename = stem+"-InteriorEnvelope.obj"
                try EnvelopeOBJWriter.data(envelope,openings:floor.inclinedOpenings ?? [],elevation:floor.elevation ?? 0).write(to:floorDirectory.appendingPathComponent(filename),options:.atomic)
                files.append(relative+"/"+filename)
            }
            if selection == .everything {
            var options = RevitExportOptions();options.includeMEP = false
            if let elevation = floor.elevation { for story in house.stories { options.storeyElevations[story.index] = elevation } }
            let ifcName = stem+".ifc"
            var singleFloor = revision;singleFloor.floors = [floor];singleFloor.stairLinks = nil
            try RevitIFCExporter.export(projectLayout:singleFloor,projectName:projectName,options:options).write(to:floorDirectory.appendingPathComponent(ifcName),options:.atomic)
            files.append(relative+"/"+ifcName)
            }
            if selection.models {
            var single = revision;single.floors = [floor];single.stairLinks = nil
            let usdzName = stem+".usdz"
            try ProjectUSDCExporter.write(single,to:floorDirectory.appendingPathComponent(usdzName))
            files.append(relative+"/"+usdzName)
            }
            if selection.report {
            let reportName = stem+"-Report.pdf"
            let report = ProjectReport(name:projectName+" — "+floor.name,generatedAt:Date(),notes:"Accepted layout revision \(revision.revision)",scans:[.init(title:floor.name,house:house,detailLines:[])],photos:[],unresolved:revision.unresolved)
            try ProjectReportRenderer.pdf(report,locale:locale,unit:unit,includePhotos:false).write(to:floorDirectory.appendingPathComponent(reportName),options:.atomic)
            files.append(relative+"/"+reportName)
            }
            manifest.floors.append(.init(id:floor.id,name:floor.name,order:floor.order,elevation:floor.elevation,files:files,areas:floor.areas))
        }
        manifest.files = ["accepted-layout.json","manifest.json"]
        if selection == .everything {
            let usd = ArchivePath.component(projectName)+".usdc",ifc = ArchivePath.component(projectName)+".ifc"
            try ProjectUSDCExporter.write(revision,to:root.appendingPathComponent(usd))
            try RevitIFCExporter.export(projectLayout:revision,projectName:projectName).write(to:root.appendingPathComponent(ifc),options:.atomic)
            manifest.files += [usd,ifc]
        }
        if selection == .everything || selection == .pdf {
            let pdf = ArchivePath.component(projectName)+"-Drawings.pdf"
            try ProjectDrawingSet.pdf(revision,projectName:projectName,preset:preset,locale:locale,unit:unit).write(to:root.appendingPathComponent(pdf),options:.atomic)
            manifest.files.append(pdf)
        }
        if selection.report && !savedReports.isEmpty {
            let directory = root.appendingPathComponent("Reports/Saved",isDirectory:true)
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            var names = Set<String>(),hashes = Set<String>()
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
        let encoder = JSONEncoder();encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        try encoder.encode(revision).write(to:root.appendingPathComponent("accepted-layout.json"),options:.atomic)
        try encoder.encode(manifest).write(to:root.appendingPathComponent("manifest.json"),options:.atomic)
        try ArchiveExporter.zip(directory:root,to:destination)
    }
}
