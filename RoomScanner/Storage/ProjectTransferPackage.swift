import Foundation

/// Native directory document: original packages stay byte-compatible inside Payload.
enum ProjectTransferPackage {
    static let fileExtension = "dwalkproject"
    struct File:Codable,Equatable { let path:String; let bytes:Int; let sha256:String }
    struct Manifest:Codable { var schemaVersion = 1; let id:UUID; let index:ProjectIndex; let files:[File] }
    struct ImportJournal:Codable {
        var schemaVersion = 1
        let transferID:UUID
        let index:ProjectIndex
        let files:[File]
    }
    static let journalName = ".import-recovery.json"
    static func write(projectID:UUID,index:ProjectIndex,entries:[ProjectLibraryEntry],notesRoot:URL,to destination:URL) throws {
        try index.validate(); try Task.checkCancellation()
        guard let project = index.projects.first(where:{ $0.id == projectID }),!project.isUnsorted else { throw CocoaError(.fileReadCorruptFile) }
        var selected = try ProjectPayload.subset(index,ids:[projectID])
        // A saved design also needs its source scan on the receiving device.
        for ref in project.references where ref.kind.rawValue.hasPrefix("design") {
            let kind:ProjectReference.Kind = ref.kind == .designHouse ? .house : ref.kind == .designRoom ? .room : .technicalRoom
            let designSource: SceneEditDocument.Source = kind == .house ? .house : kind == .room ? .room : .technical
            guard let entry = entries.first(where: { $0.reference == ref }),
                  let design = try SceneEditStore.read(entry.url, source: designSource, id: ref.itemID) else { throw CocoaError(.fileNoSuchFile) }
            let source = ProjectReference(kind:kind,itemID:design.evidenceID(in: entry.root),library:ref.library)
            if !selected.projects[0].references.contains(source) { selected.projects[0].references.append(source) }
        }
        try selected.validate()
        let local = try ProjectPayload.local(selected)
        let stage = try PackageReplacement.staging(for:destination)
        defer { try? FileManager.default.removeItem(at:stage) }
        let payload = stage.appendingPathComponent("Payload")
        try FileManager.default.createDirectory(at:payload,withIntermediateDirectories:true)
        for ref in selected.projects[0].references {
            try Task.checkCancellation()
            guard let entry = entries.first(where:{ $0.reference == ref }) else { throw CocoaError(.fileNoSuchFile) }
            let target = try ProjectPayload.checked(ProjectPayload.path(ref),root:payload)
            try ProjectPayload.copy(entry.url,to:target)
        }
        let projectData = notesRoot.appendingPathComponent("Projects/\(projectID.uuidString)")
        if FileManager.default.fileExists(atPath:projectData.path) {
            // Only project-owned data, never app credentials, settings or unrelated projects.
            for name in ["ARNotes","Exports","layout-revisions.json","layout-capture-drafts.json"] {
                let source = projectData.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath:source.path) {
                    try ProjectPayload.copy(source,to:payload.appendingPathComponent("Projects/\(projectID.uuidString)/\(name)"))
                }
            }
        }
        try ProjectLayoutTransfer.prepare(root:payload,projectID:projectID)
        let measurementBaseline = try ElementMeasurementTransfer.prepare(sourceRoot:notesRoot,stagedRoot:payload,projectID:projectID,availableSources:Set(local.projects[0].references))
        let reviewBaseline = try ElementReviewTransfer.prepare(sourceRoot:notesRoot,stagedRoot:payload,projectID:projectID,availableSources:Set(local.projects[0].references))
        let notes = ARNoteStore.url(root:payload,projectID:projectID)
        if FileManager.default.fileExists(atPath:notes.path) {
            _ = try ARNoteStore.update(root:payload,projectID:projectID) { value in
                for i in value.notes.indices { value.notes[i].reference.library = "local" }
            }
        }
        let manifest = Manifest(id:UUID(),index:local,files:try inventory(payload))
        try ProjectPayload.encode(manifest).write(to:stage.appendingPathComponent("manifest.json"),options:.atomic)
        // Catalogue changes during copying invalidate the export, rather than dropping metadata.
        guard try ProjectPayload.subset(ProjectIndexStore.read(root:notesRoot),ids:[projectID]) == ProjectPayload.subset(index,ids:[projectID]) else { throw CocoaError(.fileReadUnknown) }
        try ElementReviewTransfer.verifyUnchanged(reviewBaseline,root:notesRoot,projectID:projectID)
        try ElementMeasurementTransfer.verifyUnchanged(measurementBaseline,root:notesRoot,projectID:projectID)
        try Task.checkCancellation(); try PackageReplacement.commit(stage,to:destination)
    }
    static func receive(_ source:URL,root:URL) throws -> UUID {
        try recoverImports(root:root)
        try SafePackageRead.validate(source,entries:100_001,total:ProjectPayload.maximumBytes)
        let manifest = try JSONDecoder().decode(Manifest.self,from:SafePackageRead.data(source.appendingPathComponent("manifest.json"),root:source,maximum:16*1_048_576,preflight:false))
        try manifest.index.validate()
        guard manifest.schemaVersion == 1,manifest.index.projects.count == 1,
              let project = manifest.index.projects.first,!project.isUnsorted,
              project.references.allSatisfy({ $0.library == "local" }) else { throw CocoaError(.fileReadCorruptFile) }
        if try ProjectReceiptStore.read(root:root,id:project.id)?.transferID == manifest.id,
           try ProjectIndexStore.read(root:root).projects.contains(where:{ $0.id == project.id }) { return project.id }
        let stage = root.appendingPathComponent(".project-import-"+UUID().uuidString)
        var retainRecovery = false
        defer { if !retainRecovery { try? FileManager.default.removeItem(at:stage) } }
        try ProjectPayload.copy(source.appendingPathComponent("Payload"),to:stage)
        guard try inventory(stage) == manifest.files else { throw CocoaError(.fileReadCorruptFile) }
        for ref in project.references { try validate(ref,root:stage) }
        try ElementReviewTransfer.validateIncoming(root:stage,projectID:project.id,availableSources:Set(project.references))
        try ElementMeasurementTransfer.validateIncoming(root:stage,projectID:project.id,availableSources:Set(project.references))
        let notes = try ARNoteStore.read(root:stage,projectID:project.id)
        guard notes.index.notes.allSatisfy({ project.references.contains($0.reference) }) else { throw CocoaError(.fileReadCorruptFile) }
        let owned = "Projects/\(project.id.uuidString)"
        let allowed = project.references.map(ProjectPayload.path)+[owned]
        guard manifest.files.allSatisfy({ file in allowed.contains { file.path == $0 || file.path.hasPrefix($0+"/") } }) else { throw CocoaError(.fileReadNoPermission) }
        let receipt = ProjectReceiptStore.Receipt(transferID:manifest.id,projectID:project.id,receivedAt:Date())
        let receiptURL = ProjectReceiptStore.url(root:stage,id:project.id)
        try FileManager.default.createDirectory(at:receiptURL.deletingLastPathComponent(),withIntermediateDirectories:true)
        try ProjectPayload.encode(receipt).write(to:receiptURL,options:.atomic)
        // Durable intent precedes all publication moves. Restart recovery can
        // restore a partial import without guessing which files belonged to it.
        let journal = ImportJournal(transferID:manifest.id,index:manifest.index,files:try inventory(stage))
        let journalData = try ProjectPayload.encode(journal)
        var moved:[(URL,URL)] = []
        func rollback() {
            for (target,original) in moved.reversed() where FileManager.default.fileExists(atPath:target.path) {
                do { try FileManager.default.moveItem(at:target,to:original) }
                catch { retainRecovery = true }
            }
        }
        do { _ = try ProjectIndexStore.update(root:root,rollbackOnFailure:rollback) { current in
            var merged = current; try ProjectPayload.merge(manifest.index,into:&merged)
            let paths = project.references.map(ProjectPayload.path)+[owned]
            let pairs = try paths.map { path -> (URL,URL) in
                let original = try ProjectPayload.checked(path,root:stage),target = try ProjectPayload.checked(path,root:root)
                guard !FileManager.default.fileExists(atPath:target.path) else { throw CocoaError(.fileWriteFileExists) }
                return (original,target)
            }
            for (_,target) in pairs {
                try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
            }
            // Share the catalogue lock with restart recovery, so foreground
            // maintenance cannot roll back an import that is still publishing.
            try journalData.write(to:stage.appendingPathComponent(journalName),options:.atomic)
            for (original,target) in pairs {
                try FileManager.default.moveItem(at:original,to:target); moved.append((target,original))
            }
            current = merged
        } } catch { rollback(); throw error }
        return project.id
    }
    /// Recover only our journalled, byte-matching publication. Conflicts/edits
    /// retain both copies and abort; recovery never overwrites a recipient file.
    @discardableResult static func recoverImports(root:URL) throws -> Int {
        let fm = FileManager.default
        guard fm.fileExists(atPath:root.path) else { return 0 }
        let stages = try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter {
            $0.lastPathComponent.hasPrefix(".project-import-") &&
            UUID(uuidString:String($0.lastPathComponent.dropFirst(".project-import-".count))) != nil
        }
        var recovered = 0
        for stage in stages.sorted(by:{ $0.path < $1.path }) {
            let file = stage.appendingPathComponent(journalName)
            // A pre-publication cancelled copy has no journal; never infer intent.
            guard fm.fileExists(atPath:file.path) else { continue }
            let journal = try JSONDecoder().decode(ImportJournal.self,from:SafePackageRead.data(file,root:stage,maximum:16*1_048_576,preflight:false))
            try journal.index.validate()
            guard journal.schemaVersion == 1,journal.index.projects.count == 1,
                  let project = journal.index.projects.first,!project.isUnsorted,
                  project.references.allSatisfy({ $0.library == "local" }),journal.files.count <= 100_000 else { throw CocoaError(.fileReadCorruptFile) }
            let paths = project.references.map(ProjectPayload.path)+["Projects/\(project.id.uuidString)"]
            guard Set(journal.files.map(\.path)).count == journal.files.count,
                  journal.files.allSatisfy({ item in item.bytes >= 0 && paths.contains { item.path == $0 || item.path.hasPrefix($0+"/") } }) else { throw CocoaError(.fileReadCorruptFile) }
            _ = try ProjectIndexStore.update(root:root) { current in
                let pairs = try paths.map { (try ProjectPayload.checked($0,root:stage),try ProjectPayload.checked($0,root:root)) }
                if current.projects.contains(where:{ $0.id == project.id }) {
                    guard try ProjectReceiptStore.read(root:root,id:project.id)?.transferID == journal.transferID,
                          pairs.allSatisfy({ !fm.fileExists(atPath:$0.0.path) && fm.fileExists(atPath:$0.1.path) }) else { throw CocoaError(.fileWriteFileExists) }
                    // Catalogue publication finished. Keep any later recipient edits.
                } else {
                    let existing = Set(current.projects.flatMap(\.references))
                    guard existing.isDisjoint(with:project.references) else { throw CocoaError(.fileWriteFileExists) }
                    // Validate every asset before moving any. An edited/conflicting
                    // asset is retained for explicit review, never erased.
                    for (path,pair) in zip(paths,pairs) {
                        let staged = fm.fileExists(atPath:pair.0.path),published = fm.fileExists(atPath:pair.1.path)
                        guard staged != published else { throw CocoaError(.fileWriteFileExists) }
                        let expected = journal.files.filter { $0.path == path || $0.path.hasPrefix(path+"/") }.sorted { $0.path < $1.path }
                        let actual = try fingerprint(staged ? pair.0 : pair.1,path:path)
                        guard actual == expected else { throw CocoaError(.fileReadCorruptFile) }
                    }
                    for (original,target) in pairs.reversed() where fm.fileExists(atPath:target.path) {
                        try fm.createDirectory(at:original.deletingLastPathComponent(),withIntermediateDirectories:true)
                        try fm.moveItem(at:target,to:original)
                    }
                }
                // Only known assets plus our journal may be removed from staging.
                let remaining = try inventory(stage).filter { $0.path != journalName }
                guard remaining.allSatisfy({ journal.files.contains($0) }) else { throw CocoaError(.fileReadCorruptFile) }
                try fm.removeItem(at:stage)
            }
            recovered += 1
        }
        return recovered
    }
    private static func fingerprint(_ asset:URL,path:String) throws -> [File] {
        let info = try asset.resourceValues(forKeys:[.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard info.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
        if info.isDirectory == true { return try inventory(asset).map { File(path:path+"/"+$0.path,bytes:$0.bytes,sha256:$0.sha256) } }
        guard info.isRegularFile == true,let bytes = info.fileSize,bytes <= ProjectPayload.maximumBytes else { throw CocoaError(.fileReadCorruptFile) }
        return [File(path:path,bytes:bytes,sha256:try ExportChecksum.sha256(asset))]
    }
    static func inventory(_ root:URL) throws -> [File] {
        try SafePackageRead.validate(root,entries:100_000,total:ProjectPayload.maximumBytes)
        // Foundation may enumerate /var through its /private/var alias. Use one
        // canonical root for enumeration and relative paths so moving a transfer
        // cannot change its inventory or recovery fingerprints.
        let base = root.resolvingSymlinksInPath().standardizedFileURL
        var failure:Error?
        guard let items = FileManager.default.enumerator(at:base,includingPropertiesForKeys:[.isRegularFileKey,.fileSizeKey],errorHandler:{ _,error in failure = error; return false }) else { throw CocoaError(.fileReadUnknown) }
        var files:[File] = []
        for case let file as URL in items {
            try Task.checkCancellation()
            let info = try file.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey])
            if info.isRegularFile == true {
                let components = file.standardizedFileURL.pathComponents
                guard components.starts(with:base.pathComponents),components.count > base.pathComponents.count else { throw CocoaError(.fileReadNoPermission) }
                let path = components.dropFirst(base.pathComponents.count).joined(separator:"/")
                _ = try ProjectPayload.checked(path,root:base)
                files.append(.init(path:path,bytes:info.fileSize ?? 0,sha256:try ExportChecksum.sha256(file)))
            }
        }
        if let failure { throw failure }
        guard Set(files.map { $0.path.precomposedStringWithCanonicalMapping.lowercased() }).count == files.count else { throw CocoaError(.fileReadCorruptFile) }
        return files.sorted { $0.path < $1.path }
    }
    private static func validate(_ ref:ProjectReference,root:URL) throws {
        let file = try ProjectPayload.checked(ProjectPayload.path(ref),root:root)
        switch ref.kind {
        case .room:
            guard try RoomPackage.readRecord(from:file).id == ref.itemID,try RoomPackage.readPlan(from:file).id == ref.itemID else { throw CocoaError(.fileReadCorruptFile) }
        case .house:
            guard try HousePackage.readRecord(from:file).id == ref.itemID,try HousePackage.readHouse(from:file).id == ref.itemID else { throw CocoaError(.fileReadCorruptFile) }
        case .technicalRoom:
            guard try TechnicalRoomPackage.read(from:file).manifest.id == ref.itemID else { throw CocoaError(.fileReadCorruptFile) }
        default:
            let source:SceneEditDocument.Source = ref.kind == .designHouse ? .house : ref.kind == .designRoom ? .room : .technical
            guard try SceneEditStore.read(file,source:source,id:ref.itemID) != nil else { throw CocoaError(.fileReadCorruptFile) }
        }
    }
}
