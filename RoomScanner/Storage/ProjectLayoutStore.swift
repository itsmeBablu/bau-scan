import Foundation

/// One atomic journal contains the accepted revision and undo history. A crash
/// before replacement retains the previous journal; raw packages are untouched.
enum ProjectLayoutStore {
    enum Failure: Error { case stale, invalid, noUndo }
    struct Journal: Codable, Equatable {
        var current: ProjectLayoutRevision
        var history: [ProjectLayoutRevision] = []
    }
    static func url(root:URL,projectID:UUID) -> URL {
        root.appendingPathComponent("Projects",isDirectory:true)
            .appendingPathComponent(projectID.uuidString,isDirectory:true)
            .appendingPathComponent("layout-revisions.json")
    }
    static func validatePath(_ file:URL,root:URL) throws {
        let base = root.resolvingSymlinksInPath().standardizedFileURL
        var path = file.standardizedFileURL
        while path.pathComponents.count > root.standardizedFileURL.pathComponents.count {
            if FileManager.default.fileExists(atPath:path.path),try path.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink == true { throw Failure.invalid }
            path.deleteLastPathComponent()
        }
        // Foundation can canonicalize an existing /private/var root to /var
        // while leaving a nonexistent descendant in /private/var. Resolve the
        // nearest existing ancestor, then append only the missing components.
        var ancestor = file.standardizedFileURL,missing:[String] = []
        while !FileManager.default.fileExists(atPath:ancestor.path),ancestor.pathComponents.count > 1 {
            missing.append(ancestor.lastPathComponent);ancestor.deleteLastPathComponent()
        }
        var resolved = ancestor.resolvingSymlinksInPath().standardizedFileURL
        for component in missing.reversed() { resolved.appendPathComponent(component) }
        guard resolved.pathComponents.starts(with:base.pathComponents),resolved.pathComponents.count > base.pathComponents.count else { throw Failure.invalid }
    }

    private static func decode(_ file:URL,projectID:UUID) throws -> Journal? {
        guard FileManager.default.fileExists(atPath:file.path) else { return nil }
        let attributes = try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard attributes.isRegularFile == true,attributes.isSymbolicLink != true,
              (attributes.fileSize ?? Int.max) <= 64*1_048_576 else { throw Failure.invalid }
        let journal = try JSONDecoder().decode(Journal.self,from:Data(contentsOf:file))
        for revision in [journal.current]+journal.history {
            try revision.validate()
            guard revision.projectID == projectID else { throw Failure.invalid }
        }
        guard journal.history.count <= 20 else { throw Failure.invalid }
        return journal
    }
    static func read(root:URL,projectID:UUID) throws -> Journal? {
        let file = url(root:root,projectID:projectID)
        try validatePath(file,root:root)
        let backup = PackageReplacement.backup(for:file)
        try validatePath(backup,root:root)
        guard FileManager.default.fileExists(atPath:file.path) || FileManager.default.fileExists(atPath:backup.path) else { return nil }
        if FileManager.default.fileExists(atPath:backup.path) {
            try RoomPackage.coordinatedWrite(at:file,options:.forMerging) { try PackageReplacement.recover($0) }
        }
        return try RoomPackage.coordinatedRead(at:file) { try decode($0,projectID:projectID) }
    }
    @discardableResult
    static func apply(_ proposed:ProjectLayoutRevision,expectedRevision:Int?,root:URL) throws -> Journal {
        try proposed.validate()
        return try edit(root:root,projectID:proposed.projectID) { old in
            guard old?.current.revision == expectedRevision,
                  proposed.revision == (expectedRevision ?? 0)+1 else { throw Failure.stale }
            var history = old?.history ?? []
            if let old { history.append(old.current) }
            return Journal(current:proposed,history:Array(history.suffix(20)))
        }
    }
    @discardableResult
    static func begin(original:ProjectLayoutRevision,adjusted:ProjectLayoutRevision,root:URL) throws -> Journal {
        try original.validate();try adjusted.validate()
        guard original.projectID == adjusted.projectID,original.revision == 1,adjusted.revision == 2 else { throw Failure.invalid }
        return try edit(root:root,projectID:original.projectID) { old in
            guard old == nil else { throw Failure.stale }
            return Journal(current:adjusted,history:[original])
        }
    }
    /// Saved-capture Adjust Plan must retain thickness/locks and all journal
    /// metadata, not replace an accepted floor with a geometry-only record.
    @discardableResult
    static func applyHouseAdjustment(original:House,adjusted:House,expectedRevision:Int?,root:URL) throws -> Journal {
        guard original.id == adjusted.id else { throw Failure.invalid }
        if let old = try read(root:root,projectID:original.id) {
            guard old.current.revision == expectedRevision,old.current.floors.count == 1,
                  old.current.floors[0].house == original else { throw Failure.stale }
            var next = old.current;next.revision += 1;next.floors[0].house = adjusted
            return try apply(next,expectedRevision:expectedRevision,root:root)
        }
        guard expectedRevision == nil else { throw Failure.stale }
        let floor = ProjectLayoutRevision.Floor(id:original.id,name:original.name,order:0,elevation:nil,house:original,sources:[])
        let before = ProjectLayoutRevision(projectID:original.id,revision:1,floors:[floor],unresolved:[])
        var after = before;after.revision = 2;after.floors[0].house = adjusted
        return try begin(original:before,adjusted:after,root:root)
    }

    @discardableResult
    static func undo(root:URL,projectID:UUID,expectedRevision:Int) throws -> Journal {
        try edit(root:root,projectID:projectID) { old in
            guard var old,old.current.revision == expectedRevision else { throw Failure.stale }
            guard var previous = old.history.popLast() else { throw Failure.noUndo }
            previous.revision = expectedRevision+1
            return Journal(current:previous,history:old.history)
        }
    }
    private static func edit(root:URL,projectID:UUID,change:(Journal?) throws -> Journal) throws -> Journal {
        let file = url(root:root,projectID:projectID)
        try validatePath(file,root:root)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        var result:Journal?
        let evidenceFile = ElementMeasurementStore.url(root:root,projectID:projectID)
        try validatePath(evidenceFile,root:root)
        try RoomPackage.coordinatedWrites(at:file,and:evidenceFile,options:.forMerging) { target,evidenceURL in
            try validatePath(PackageReplacement.backup(for:target),root:root)
            try PackageReplacement.recover(target)
            try validatePath(target,root:root)
            let next = try change(decode(target,projectID:projectID))
            try next.current.validate()
            if next.current.floors.contains(where:{!($0.elementDimensionOverrides ?? []).isEmpty}) {
                try ElementDimensionOverride.validateEvidence(next.current,document:ElementMeasurementStore.readCoordinated(at:evidenceURL,root:root,projectID:projectID))
            }
            let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(next)
            guard data.count <= 64*1_048_576 else { throw Failure.invalid }
            let stage = target.deletingLastPathComponent().appendingPathComponent(".layout-writing-"+UUID().uuidString)
            defer { try? FileManager.default.removeItem(at:stage) }
            try data.write(to:stage,options:.atomic)
            try PackageReplacement.commit(stage,to:target);result = next
        }
        guard let result else { throw Failure.invalid }; return result
    }
}
