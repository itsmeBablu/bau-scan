import Foundation

/// Extends the existing project-owned payload, not the native scan formats.
/// Sender snapshots/history are immutable; only staged references are localized.
enum ElementMeasurementTransfer {
    static func localize(_ document:ElementMeasurement.Document,availableSources:Set<ProjectReference>) throws -> ElementMeasurement.Document {
        try document.validate()
        func local(_ reference:ProjectReference) -> ProjectReference { var value = reference;value.library = "local";return value }
        let references = Set(document.observations.flatMap(\.sources))
        guard Set(references.map(local)).count == references.count else { throw CocoaError(.fileWriteFileExists) }
        var result = document
        for i in result.observations.indices {
            result.observations[i].sources = result.observations[i].sources.map(local)
            let missing = result.observations[i].sources.contains {!availableSources.contains($0)}
            if missing && result.observations[i].unresolvedReason == nil {
                result.observations[i].unresolvedReason = "Source unavailable in transferred project"
            }
        }
        try result.validate();return result
    }
    /// Returns the original baseline for a final concurrent-write check.
    static func prepare(sourceRoot:URL,stagedRoot:URL,projectID:UUID,availableSources:Set<ProjectReference>) throws -> ElementMeasurement.Document? {
        let document = try ElementMeasurementStore.read(root:sourceRoot,projectID:projectID)
        let original = ElementMeasurementStore.url(root:sourceRoot,projectID:projectID)
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:original).path) else { throw PackageReplacement.RecoveryConflict.existingBackup }
        guard FileManager.default.fileExists(atPath:original.path) else {
            try validateLayouts(root:stagedRoot,projectID:projectID,document:document);return nil
        }
        let target = ElementMeasurementStore.url(root:stagedRoot,projectID:projectID)
        try ProjectLayoutStore.validatePath(target,root:stagedRoot)
        try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
        let data = try ProjectPayload.encode(localize(document,availableSources:availableSources))
        try data.write(to:target,options:.atomic)
        try validateLayouts(root:stagedRoot,projectID:projectID,document:localize(document,availableSources:availableSources))
        let notice = """
        Measurement evidence format 1. Recording evidence does not apply geometry.
        Physical accuracy is unknown; registration residual and repeat spread are not accuracy.
        Missing or historical associations must be reviewed before using a measurement.
        Older app versions may omit this independent companion on re-export and may
        drop optional layout override fields on resave. Keep the original transfer.
        """
        try Data(notice.utf8).write(to:target.deletingLastPathComponent().appendingPathComponent("measurement-compatibility.txt"),options:.atomic)
        return document
    }
    static func validateIncoming(root:URL,projectID:UUID,availableSources:Set<ProjectReference>) throws {
        let file = ElementMeasurementStore.url(root:root,projectID:projectID)
        // A sender must resolve its own backups; never publish one at the receiver.
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:file).path) else { throw ElementMeasurement.Failure.invalid }
        let document = try ElementMeasurementStore.read(root:root,projectID:projectID)
        try validateLayouts(root:root,projectID:projectID,document:document)
        for observation in document.observations {
            guard observation.sources.allSatisfy({ reference in
                reference.library == "local" && (availableSources.contains(reference) || observation.unresolvedReason != nil)
            }) else { throw ElementMeasurement.Failure.invalid }
        }
    }
    private static func validateLayouts(root:URL,projectID:UUID,document:ElementMeasurement.Document) throws {
        if let journal = try ProjectLayoutStore.read(root:root,projectID:projectID) {
            for revision in [journal.current]+journal.history where revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) {
                try ElementDimensionOverride.validateEvidence(revision,document:document)
            }
        }
        let draft = ProjectLayoutStore.url(root:root,projectID:projectID).deletingLastPathComponent().appendingPathComponent("layout-capture-drafts.json")
        if FileManager.default.fileExists(atPath:draft.path) {
            try ProjectLayoutStore.validatePath(draft,root:root)
            let revision = try JSONDecoder().decode(ProjectLayoutRevision.self,from:SafePackageRead.data(draft,root:root,maximum:64*1_048_576))
            if revision.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) { try ElementDimensionOverride.validateEvidence(revision,document:document) }
        }
    }
    static func verifyUnchanged(_ baseline:ElementMeasurement.Document?,root:URL,projectID:UUID) throws {
        let current = try ElementMeasurementStore.read(root:root,projectID:projectID)
        let file = ElementMeasurementStore.url(root:root,projectID:projectID)
        guard !FileManager.default.fileExists(atPath:PackageReplacement.backup(for:file).path),
              baseline.map({$0 == current}) ?? (!FileManager.default.fileExists(atPath:file.path)) else { throw ElementMeasurement.Failure.stale }
    }
}
