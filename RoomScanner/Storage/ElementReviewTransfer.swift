import Foundation

/// Extends the existing project-owned payload, not the native scan formats.
/// Sender snapshots/history are immutable; only staged references are localized.
enum ElementReviewTransfer {
    static func localize(_ document:ElementReview.Document,availableSources:Set<ProjectReference>) throws -> ElementReview.Document {
        try document.validate()
        func local(_ reference:ProjectReference) -> ProjectReference { var value = reference;value.library = "local";return value }
        let references = Set(document.events.flatMap(\.sources))
        guard Set(references.map(local)).count == references.count else { throw CocoaError(.fileWriteFileExists) }
        var result = document
        for i in result.events.indices {
            result.events[i].sources = result.events[i].sources.map(local)
            let missing = result.events[i].sources.filter {!availableSources.contains($0)}.map(\.itemID)
            result.events[i].unresolvedSourceIDs = Array(Set(result.events[i].unresolvedSourceIDs+missing)).sorted {$0.uuidString < $1.uuidString}
        }
        try result.validate();return result
    }
    /// Returns the original baseline for a final concurrent-write check.
    static func prepare(sourceRoot:URL,stagedRoot:URL,projectID:UUID,availableSources:Set<ProjectReference>) throws -> ElementReview.Document? {
        let document = try ElementReviewStore.read(root:sourceRoot,projectID:projectID)
        let original = ElementReviewStore.url(root:sourceRoot,projectID:projectID)
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:original).path) else { throw PackageReplacement.RecoveryConflict.existingBackup }
        guard FileManager.default.fileExists(atPath:original.path) else { return nil }
        let target = ElementReviewStore.url(root:stagedRoot,projectID:projectID)
        try ProjectLayoutStore.validatePath(target,root:stagedRoot)
        try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
        let data = try ProjectPayload.encode(localize(document,availableSources:availableSources))
        try data.write(to:target,options:.atomic)
        return document
    }
    static func validateIncoming(root:URL,projectID:UUID,availableSources:Set<ProjectReference>) throws {
        let file = ElementReviewStore.url(root:root,projectID:projectID)
        // A sender must resolve its own backups; never publish one at the receiver.
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:file).path) else { throw ElementReview.Failure.invalid }
        let document = try ElementReviewStore.read(root:root,projectID:projectID)
        for event in document.events {
            guard event.sources.allSatisfy({ reference in
                reference.library == "local" && (availableSources.contains(reference) || event.unresolvedSourceIDs.contains(reference.itemID))
            }) else { throw ElementReview.Failure.invalid }
        }
    }
    static func verifyUnchanged(_ baseline:ElementReview.Document?,root:URL,projectID:UUID) throws {
        let current = try ElementReviewStore.read(root:root,projectID:projectID)
        let file = ElementReviewStore.url(root:root,projectID:projectID)
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:file).path),
              baseline.map({$0 == current}) ?? (!FileManager.default.fileExists(atPath:file.path)) else { throw ElementReview.Failure.stale }
    }
}
