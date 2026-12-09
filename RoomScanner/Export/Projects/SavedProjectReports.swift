import Foundation
import CoreGraphics

/// Historical project PDFs retain their provenance; never present them as the
/// current accepted layout revision. Snapshot bytes before archive generation.
enum SavedProjectReports {
    struct Report {
        var name:String
        var data:Data
        var requestID:String?
        var sha256:String
    }
    static func snapshot(root:URL,projectID:UUID) throws -> [Report] {
        let folder = ProjectArtifacts.directory(root:root,projectID:projectID)
        guard FileManager.default.fileExists(atPath:folder.path) else { return [] }
        try ProjectArtifacts.checkFolders(root:root,projectID:projectID)
        let records = try ProjectArtifactIndex.records(root:root,projectID:projectID)
        var known:[String:ProjectArtifactIndex.Record] = [:]
        for record in records {
            if let previous = known[record.filename],previous.sha256 != record.sha256 { throw CocoaError(.fileReadCorruptFile) }
            known[record.filename] = record
        }
        return try RoomPackage.coordinatedRead(at:folder) { directory in
            var result:[Report] = [],seen = Set<String>(),total = 0
            for file in try ProjectArtifacts.files(root:root,projectID:projectID) where file.pathExtension.lowercased() == "pdf" {
                try Task.checkCancellation()
                if let record = known[file.lastPathComponent],record.request.kind != .report { continue }
                let data = try SafePackageRead.data(directory.appendingPathComponent(file.lastPathComponent),root:directory,maximum:100*1_048_576,preflight:false)
                let hash = ExportChecksum.digest(data)
                if let record = known[file.lastPathComponent],hash != record.sha256 { throw CocoaError(.fileReadCorruptFile) }
                guard let provider = CGDataProvider(data:data as CFData),let pdf = CGPDFDocument(provider),!pdf.isEncrypted,pdf.numberOfPages > 0 else { throw CocoaError(.fileReadCorruptFile) }
                guard seen.insert(hash).inserted else { continue }
                total += data.count
                guard total <= 256*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
                result.append(.init(name:file.deletingPathExtension().lastPathComponent,data:data,requestID:known[file.lastPathComponent]?.id,sha256:hash))
            }
            return result
        }
    }
}
