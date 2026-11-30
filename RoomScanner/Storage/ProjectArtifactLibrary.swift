import Foundation

enum ProjectArtifactCategory:String,CaseIterable,Identifiable {
    case all = "All",reports = "Reports and exports",plans = "Plans",cad = "CAD/BIM",models = "3D",photos = "Photos",audio = "Audio",archives = "Archives"
    var id:String { rawValue }
    static func category(_ file:URL) -> Self {
        switch file.pathExtension.lowercased() {
        case "pdf","csv": return .reports
        case "png","svg": return .plans
        case "dxf","ifc","json": return .cad
        case "usdz","obj","mtl","stl","ply","glb","gltf": return .models
        case "jpg","jpeg","heic": return .photos
        case "m4a","aac","wav","mp3": return .audio
        default: return file.lastPathComponent.lowercased().contains("photos") ? .photos : .archives
        }
    }
}

struct ProjectArtifactFile:Identifiable {
    let url:URL
    let bytes:Int64
    let modified:Date
    var id:URL { url }
    var category:ProjectArtifactCategory { .category(url) }
    var legacy:Bool { UUID(uuidString:url.deletingPathExtension().lastPathComponent) != nil }
}

extension ProjectArtifacts {
    static let supportedExtensions:Set<String> = ["pdf","csv","zip","png","svg","dxf","ifc","json","usdz","obj","mtl","stl","ply","glb","gltf","jpg","jpeg","heic","m4a","aac","wav","mp3"]
    static func prepareDirectory(root:URL,projectID:UUID) throws -> URL {
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        var folder = root
        for component in ["Projects",projectID.uuidString,"Exports"] {
            folder.appendPathComponent(component)
            if FileManager.default.fileExists(atPath:folder.path) {
                let info = try folder.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
                guard info.isDirectory == true,info.isSymbolicLink != true else { throw CocoaError(.fileWriteNoPermission) }
            } else { try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false) }
        }
        return folder
    }
    static func inspect(root:URL,projectID:UUID) throws -> [ProjectArtifactFile] {
        let dir = directory(root:root,projectID:projectID)
        guard FileManager.default.fileExists(atPath:dir.path) else { return [] }
        try checkFolders(root:root,projectID:projectID)
        let urls = try files(root:root,projectID:projectID)
        guard urls.count <= 10_000 else { throw CocoaError(.fileReadTooLarge) }
        return try urls.map { file in
            let info = try file.resourceValues(forKeys:[.fileSizeKey,.contentModificationDateKey])
            return ProjectArtifactFile(url:file,bytes:Int64(info.fileSize ?? 0),modified:info.contentModificationDate ?? .distantPast)
        }.sorted { $0.modified == $1.modified ? $0.url.lastPathComponent < $1.url.lastPathComponent : $0.modified > $1.modified }
    }
    static func rename(_ file:URL,to name:String,root:URL,projectID:UUID) throws -> URL {
        let dir = directory(root:root,projectID:projectID)
        var result = file
        try RoomPackage.coordinatedWrite(at:dir,options:.forMerging) { folder in
            try checkFile(file,root:root,projectID:projectID)
            guard !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
            let target = folder.appendingPathComponent(ArchivePath.component(name,fallback:"Export")).appendingPathExtension(file.pathExtension)
            if target.standardizedFileURL == file.standardizedFileURL { return }
            let used = try FileManager.default.contentsOfDirectory(atPath:folder.path)
            guard !used.contains(where:{ $0.compare(target.lastPathComponent,options:[.caseInsensitive,.diacriticInsensitive]) == .orderedSame }) else { throw CocoaError(.fileWriteFileExists) }
            try FileManager.default.moveItem(at:file,to:target)
            do { try ProjectArtifactIndex.renamed(file.lastPathComponent,to:target.lastPathComponent,folder:folder) }
            catch { try FileManager.default.moveItem(at:target,to:file); throw error }
            result = target
        }
        return result
    }
    static func remove(_ file:URL,root:URL,projectID:UUID) throws {
        try RoomPackage.coordinatedWrite(at:directory(root:root,projectID:projectID),options:.forMerging) { folder in
            try checkFile(file,root:root,projectID:projectID)
            let trash = folder.appendingPathComponent(".deleted-export-"+UUID().uuidString)
            try FileManager.default.moveItem(at:file,to:trash)
            do { try ProjectArtifactIndex.removed(file.lastPathComponent,folder:folder) }
            catch { try FileManager.default.moveItem(at:trash,to:file); throw error }
            try? FileManager.default.removeItem(at:trash)
        }
    }
    private static func checkFile(_ file:URL,root:URL,projectID:UUID) throws {
        try checkFolders(root:root,projectID:projectID)
        let dir = directory(root:root,projectID:projectID).standardizedFileURL
        guard file.isFileURL,file.deletingLastPathComponent().standardizedFileURL == dir,
              !file.lastPathComponent.hasPrefix("."),supportedExtensions.contains(file.pathExtension.lowercased()) else { throw CocoaError(.fileWriteNoPermission) }
        let info = try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
        guard info.isRegularFile == true,info.isSymbolicLink != true else { throw CocoaError(.fileWriteNoPermission) }
    }
    static func checkFolders(root:URL,projectID:UUID) throws {
        var folder = root
        for component in ["Projects",projectID.uuidString,"Exports"] {
            folder.appendPathComponent(component)
            let info = try folder.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
            guard info.isDirectory == true,info.isSymbolicLink != true else { throw CocoaError(.fileWriteNoPermission) }
        }
    }
}

/// Retain a generated single-file export in its project without replacing an
/// earlier revision. Copy on disk so large meshes are not loaded into memory.
struct ProjectExportDestination: Sendable {
    let root: URL
    let projectID: UUID
    func retain(_ source: URL) throws -> URL {
        try Task.checkCancellation()
        let suffix = source.pathExtension.lowercased()
        guard ProjectArtifacts.supportedExtensions.contains(suffix) else { throw CocoaError(.fileWriteInvalidFileName) }
        let info = try source.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
        guard info.isRegularFile == true,info.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
        let before = try SavedFileRevision(source)
        let folder = try ProjectArtifacts.prepareDirectory(root:root,projectID:projectID)
        let token = UUID().uuidString
        let staged = folder.appendingPathComponent(".pending-"+token)
        defer { try? FileManager.default.removeItem(at:staged) }
        try FileManager.default.copyItem(at:source,to:staged)
        try Task.checkCancellation()
        guard try SavedFileRevision(source) == before else { throw CocoaError(.fileReadUnknown) }
        let checksum = try ExportChecksum.sha256(staged)
        var retained:URL?
        try RoomPackage.coordinatedWrite(at:folder,options:.forMerging) { _ in
            for candidate in try ProjectArtifacts.files(root:root,projectID:projectID) where candidate.pathExtension.lowercased() == suffix {
                try Task.checkCancellation()
                let revision = try SavedFileRevision(candidate)
                if revision.bytes == before.bytes,try ExportChecksum.sha256(candidate) == checksum,
                   try SavedFileRevision(candidate) == revision { retained = candidate; return }
            }
            let name = ArchivePath.component(source.deletingPathExtension().lastPathComponent)
            let destination = folder.appendingPathComponent(name+"-"+token+"."+suffix)
            try ProjectArtifacts.checkFolders(root:root,projectID:projectID)
            try FileManager.default.moveItem(at:staged,to:destination)
            retained = destination
        }
        guard let retained else { throw CocoaError(.fileWriteUnknown) }
        return retained

    }
}
