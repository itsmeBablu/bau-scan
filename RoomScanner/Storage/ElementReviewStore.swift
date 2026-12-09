import Foundation

enum ElementReviewStore {
    private static let maximumBytes = 16*1_048_576
    static func url(root:URL,projectID:UUID) -> URL {
        ProjectLayoutStore.url(root:root,projectID:projectID).deletingLastPathComponent().appendingPathComponent("element-reviews.json")
    }
    private static func decode(_ file:URL,projectID:UUID) throws -> ElementReview.Document {
        guard FileManager.default.fileExists(atPath:file.path) else { return .init(projectID:projectID) }
        let info = try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard info.isRegularFile == true,info.isSymbolicLink != true,(info.fileSize ?? Int.max) <= maximumBytes else { throw ElementReview.Failure.invalid }
        let value = try JSONDecoder().decode(ElementReview.Document.self,from:Data(contentsOf:file))
        try value.validate();guard value.projectID == projectID else { throw ElementReview.Failure.invalid };return value
    }
    static func read(root:URL,projectID:UUID) throws -> ElementReview.Document {
        let target = url(root:root,projectID:projectID),backup = PackageReplacement.backup(for:url(root:root,projectID:projectID))
        try ProjectLayoutStore.validatePath(target,root:root);try ProjectLayoutStore.validatePath(backup,root:root)
        guard FileManager.default.fileExists(atPath:target.path) || FileManager.default.fileExists(atPath:backup.path) else { return .init(projectID:projectID) }
        var result:ElementReview.Document?
        try RoomPackage.coordinatedWrite(at:target,options:.forMerging) { file in
            try PackageReplacement.recover(file)
            result = try decode(file,projectID:projectID)
        }
        guard let result else { throw ElementReview.Failure.invalid };return result
    }
    @discardableResult
    static func append(root:URL,projectID:UUID,expectedRevision:Int,floor:ProjectLayoutRevision.Floor,roomID:UUID,elementID:UUID?,status:ElementReview.Status,note:String,noteIDs:[UUID] = []) throws -> ElementReview.Document {
        // Explicit links to this project's existing notes only. They are context,
        // not an automatic spatial association or a new measurement.
        if !noteIDs.isEmpty {
            let notes = try ARNoteStore.index(root:root,projectID:projectID).notes
            guard noteIDs.count <= 100,Set(noteIDs).count == noteIDs.count,
                  noteIDs.allSatisfy({ id in notes.contains {$0.id == id && $0.projectID == projectID && floor.sources.contains($0.reference)} }) else { throw ElementReview.Failure.invalid }
        }
        let file = url(root:root,projectID:projectID)
        try ProjectLayoutStore.validatePath(file,root:root)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        var result:ElementReview.Document?
        try RoomPackage.coordinatedWrite(at:file,options:.forMerging) { target in
            try ProjectLayoutStore.validatePath(target,root:root)
            try ProjectLayoutStore.validatePath(PackageReplacement.backup(for:target),root:root)
            try PackageReplacement.recover(target)
            let old = try decode(target,projectID:projectID)
            guard old.revision == expectedRevision else { throw ElementReview.Failure.stale }
            let next = try ElementReview.appending(to:old,floor:floor,roomID:roomID,elementID:elementID,status:status,note:note,noteIDs:noteIDs)
            let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys]
            let bytes = try encoder.encode(next)
            guard bytes.count <= maximumBytes else { throw ElementReview.Failure.invalid }
            let stage = target.deletingLastPathComponent().appendingPathComponent(".element-review-writing-"+UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:stage) }
            try bytes.write(to:stage,options:.atomic)
            try PackageReplacement.commit(stage,to:target);result = next
        }
        guard let result else { throw ElementReview.Failure.invalid };return result
    }
}
