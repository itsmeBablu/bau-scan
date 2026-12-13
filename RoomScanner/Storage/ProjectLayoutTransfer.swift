import Foundation

/// Localize only the staged transfer copy. Original layouts/history and native
/// scan bytes remain untouched; AirDrop recipients use their local library.
enum ProjectLayoutTransfer {
    static func localize(_ revision:ProjectLayoutRevision) throws -> ProjectLayoutRevision {
        func reference(_ value:ProjectReference) -> ProjectReference { var value = value;value.library = "local";return value }
        var result = revision
        for i in result.floors.indices {
            let distinct = Set(result.floors[i].sources)
            guard Set(distinct.map(reference)).count == distinct.count else { throw CocoaError(.fileWriteFileExists) }
            var keys:[String:String] = [:]
            for value in result.floors[i].sources { keys[value.id] = reference(value).id }
            if var joint = result.floors[i].jointPlacement {
                joint.anchor = keys[joint.anchor] ?? joint.anchor
                joint.constraints = joint.constraints.map { constraint in
                    var value = constraint;value.first = keys[value.first] ?? value.first;value.second = keys[value.second] ?? value.second;return value
                }
                var corrections:[String:Transform2D] = [:]
                for (key,value) in joint.corrections {
                    let local = keys[key] ?? key
                    // History can reference sources no longer in the current
                    // project catalogue. Validate here too, before overwriting
                    // any pose under its localized key.
                    guard corrections[local] == nil else { throw CocoaError(.fileWriteFileExists) }
                    corrections[local] = value
                }
                joint.corrections = corrections;result.floors[i].jointPlacement = joint
            }
            if let dimensions = result.floors[i].elementDimensionOverrides {
                let refs = Set(dimensions.flatMap(\.sources))
                guard Set(refs.map(reference)).count == refs.count else { throw CocoaError(.fileWriteFileExists) }
                result.floors[i].elementDimensionOverrides = dimensions.map { value in
                    var value = value;value.sources = value.sources.map(reference)
                    if var registration = value.originalEnvelopeRegistration { registration.source = reference(registration.source);value.originalEnvelopeRegistration = registration }
                    return value
                }
            }
            result.floors[i].sources = result.floors[i].sources.map(reference)
            if let corrections = result.floors[i].fieldPlacementCorrections {
                result.floors[i].fieldPlacementCorrections = corrections.map { correction in
                    var value = correction
                    value.invalidatedRegistrations = value.invalidatedRegistrations.map { var record = $0;record.source = reference(record.source);return record }
                    return value
                }
            }
            if var registration = result.floors[i].envelopeRegistration { registration.source = reference(registration.source);result.floors[i].envelopeRegistration = registration }
            if let registrations = result.floors[i].roomRegistrations {
                result.floors[i].roomRegistrations = registrations.map { var value = $0;value.source = reference(value.source);return value }
            }
        }
        return result
    }
    static func prepare(root:URL,projectID:UUID) throws {
        let directory = ProjectLayoutStore.url(root:root,projectID:projectID).deletingLastPathComponent()
        let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys]
        if var journal = try ProjectLayoutStore.read(root:root,projectID:projectID) {
            journal.current = try localize(journal.current);journal.history = try journal.history.map(localize)
            for value in [journal.current]+journal.history { try value.validate() }
            try encoder.encode(journal).write(to:directory.appendingPathComponent("layout-revisions.json"),options:.atomic)
        }
        let draft = directory.appendingPathComponent("layout-capture-drafts.json")
        if FileManager.default.fileExists(atPath:draft.path) {
            try ProjectLayoutStore.validatePath(draft,root:root)
            let value = try JSONDecoder().decode(ProjectLayoutRevision.self,from:SafePackageRead.data(draft,root:directory,maximum:64*1_048_576))
            guard value.projectID == projectID else { throw ProjectLayoutStore.Failure.invalid }
            let localized = try localize(value);try localized.validate()
            try encoder.encode(localized).write(to:draft,options:.atomic)
        }
    }
}
