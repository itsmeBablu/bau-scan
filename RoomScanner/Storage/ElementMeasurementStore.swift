import Foundation

/// Independent approved companion; never writes into native scan packages.
enum ElementMeasurementStore {
    private static let maximumBytes = 16*1_048_576
    static func url(root:URL,projectID:UUID) -> URL {
        ProjectLayoutStore.url(root:root,projectID:projectID).deletingLastPathComponent().appendingPathComponent("element-measurements.json")
    }
    private static func decode(_ file:URL,projectID:UUID) throws -> ElementMeasurement.Document {
        guard FileManager.default.fileExists(atPath:file.path) else { return .init(projectID:projectID) }
        let info = try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard info.isRegularFile == true,info.isSymbolicLink != true,(info.fileSize ?? Int.max) <= maximumBytes else { throw ElementMeasurement.Failure.invalid }
        let value = try JSONDecoder().decode(ElementMeasurement.Document.self,from:Data(contentsOf:file))
        try value.validate();guard value.projectID == projectID else { throw ElementMeasurement.Failure.invalid };return value
    }
    /// Only call while holding the supplied file's coordinated access (or a
    /// combined access claim). This performs no nested coordinator request.
    static func readCoordinated(at target:URL,root:URL,projectID:UUID) throws -> ElementMeasurement.Document {
        try ProjectLayoutStore.validatePath(target,root:root)
        try ProjectLayoutStore.validatePath(PackageReplacement.backup(for:target),root:root)
        try PackageReplacement.recover(target)
        return try decode(target,projectID:projectID)
    }
    static func read(root:URL,projectID:UUID) throws -> ElementMeasurement.Document {
        let target = url(root:root,projectID:projectID),backup = PackageReplacement.backup(for:url(root:root,projectID:projectID))
        try ProjectLayoutStore.validatePath(target,root:root);try ProjectLayoutStore.validatePath(backup,root:root)
        guard FileManager.default.fileExists(atPath:target.path) || FileManager.default.fileExists(atPath:backup.path) else { return .init(projectID:projectID) }
        var result:ElementMeasurement.Document?
        try RoomPackage.coordinatedWrite(at:target,options:.forMerging) { file in
            result = try readCoordinated(at:file,root:root,projectID:projectID)
        }
        guard let result else { throw ElementMeasurement.Failure.invalid };return result
    }
    @discardableResult
    static func append(root:URL,projectID:UUID,expectedRevision:Int,floor:ProjectLayoutRevision.Floor? = nil,snapshots:[ElementReview.Snapshot] = [],sessions:[ElementMeasurement.Session] = [],observations:[ElementMeasurement.Observation]) throws -> ElementMeasurement.Document {
        guard !observations.isEmpty,observations.count <= 2000,snapshots.count <= 100,sessions.count <= 100 else { throw ElementMeasurement.Failure.invalid }
        let file = url(root:root,projectID:projectID)
        try ProjectLayoutStore.validatePath(file,root:root)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        var result:ElementMeasurement.Document?
        try RoomPackage.coordinatedWrite(at:file,options:.forMerging) { target in
            try ProjectLayoutStore.validatePath(target,root:root)
            try ProjectLayoutStore.validatePath(PackageReplacement.backup(for:target),root:root)
            try PackageReplacement.recover(target)
            let old = try decode(target,projectID:projectID)
            guard old.revision == expectedRevision,old.revision < Int.max-1 else { throw ElementMeasurement.Failure.stale }
            var next = old
            for snapshot in snapshots {
                if let existing = next.snapshots.first(where:{$0.id == snapshot.id}) { guard existing == snapshot else { throw ElementMeasurement.Failure.stale } }
                else { next.snapshots.append(snapshot) }
            }
            for session in sessions {
                if let existing = next.sessions.first(where:{$0.id == session.id}) { guard existing == session else { throw ElementMeasurement.Failure.stale } }
                else { next.sessions.append(session) }
            }
            guard Set(observations.map(\.id)).count == observations.count,observations.allSatisfy({new in !old.observations.contains(where:{$0.id == new.id})}) else { throw ElementMeasurement.Failure.stale }
            next.observations += observations;next.revision += 1
            try next.validate()
            for observation in observations where observation.snapshotID != nil {
                guard let floor,ElementMeasurement.mapping(observation,in:next,to:floor) == .exactSavedID else { throw ElementMeasurement.Failure.stale }
            }
            let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys]
            let bytes = try encoder.encode(next)
            guard bytes.count <= maximumBytes else { throw ElementMeasurement.Failure.invalid }
            let stage = target.deletingLastPathComponent().appendingPathComponent(".element-measurement-writing-"+UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:stage) }
            try bytes.write(to:stage,options:.atomic);try PackageReplacement.commit(stage,to:target);result = next
        }
        guard let result else { throw ElementMeasurement.Failure.invalid };return result
    }
}
