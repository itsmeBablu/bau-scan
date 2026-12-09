import Foundation

/// Partial capture remains finishable; unresolved architectural features travel
/// with the original package and can be reopened in Adjust Plan.
enum CaptureReviewEvidenceStore {
    static func write(_ evidence:RoomReviewReadiness.Evidence,in package:URL) throws {
        guard evidence.features.count <= 20_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        let data = try JSONEncoder().encode(evidence)
        guard data.count <= 8*1_048_576 else { throw CocoaError(.fileWriteOutOfSpace) }
        try RoomPackage.coordinatedWrite(at:package,options:.forMerging) { root in
            let file = root.appendingPathComponent("capture-review-evidence.json")
            if FileManager.default.fileExists(atPath:file.path),try file.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink == true { throw CocoaError(.fileWriteNoPermission) }
            try data.write(to:file,options:.atomic)
        }
    }
    static func read(in package:URL) throws -> RoomReviewReadiness.Evidence? {
        try RoomPackage.coordinatedRead(at:package) { root in
            let file = root.appendingPathComponent("capture-review-evidence.json")
            guard FileManager.default.fileExists(atPath:file.path) else { return nil }
            let data = try SafePackageRead.data(file,root:root)
            guard data.count <= 8*1_048_576 else { throw CocoaError(.fileReadCorruptFile) }
            let evidence = try JSONDecoder().decode(RoomReviewReadiness.Evidence.self,from:data)
            guard evidence.features.count <= 20_000 else { throw CocoaError(.fileReadCorruptFile) }
            return evidence
        }
    }
}
