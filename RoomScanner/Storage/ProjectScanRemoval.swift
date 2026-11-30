import Foundation

/// Library removal stages files before publishing the catalogue. Explicit deletion
/// also removes the matching design and purges staging after publication; shared
/// project evidence/exports are preserved. The legacy removal path retains trash.
enum ProjectScanRemoval {
    enum Failure:LocalizedError {
        case designDependsOnSource,changed
        var errorDescription:String? {
            switch self {
            case .designDependsOnSource: AppLanguage.text("A Studio design depends on this scan. Remove the design first; the source scan has been kept.")
            case .changed: AppLanguage.text("The project library changed. Refresh before removing this item.")
            }
        }
    }
    static func remove(_ entry:ProjectLibraryEntry,expected:ProjectIndex,catalogueRoot:URL,permanentlyDelete:Bool = false) throws -> ProjectIndex {
        try expected.validate()
        let reference = entry.reference
        let source:SceneEditDocument.Source
        switch reference.kind {
        case .room,.designRoom: source = .room
        case .house,.designHouse: source = .house
        case .technicalRoom,.designTechnical: source = .technical
        }
        let designURL = SceneEditStore.url(root:entry.root,source:source,id:reference.itemID)
        let location = StorageLocation(kind:reference.library == "icloud" ? .iCloud : .local,documentsURL:entry.root)
        let target = entry.isDesign ? designURL : source == .house ? location.housePackageURL(for:reference.itemID) : source == .room ? location.packageURL(for:reference.itemID) : entry.root.appendingPathComponent("TechnicalRooms/\(reference.itemID.uuidString).technicalroom")
        guard entry.url.standardizedFileURL.pathComponents == target.standardizedFileURL.pathComponents else { throw CocoaError(.fileWriteNoPermission) }
        let root = entry.root.resolvingSymlinksInPath().standardizedFileURL
        let relative = Array(target.standardizedFileURL.pathComponents.dropFirst(entry.root.standardizedFileURL.pathComponents.count))
        guard target.standardizedFileURL.pathComponents.starts(with:entry.root.standardizedFileURL.pathComponents),relative.count == 2 else { throw CocoaError(.fileWriteNoPermission) }
        let parent = root.appendingPathComponent(relative[0]),checked = parent.appendingPathComponent(relative[1])
        for file in [parent,checked] {
            let info = try file.resourceValues(forKeys:[.isSymbolicLinkKey])
            guard info.isSymbolicLink != true,file.resolvingSymlinksInPath().standardizedFileURL.pathComponents == file.standardizedFileURL.pathComponents else { throw CocoaError(.fileWriteNoPermission) }
        }
        let trash = parent.appendingPathComponent(".removed-"+UUID().uuidString+"-"+target.lastPathComponent)
        var moves:[(source:URL,trash:URL)] = []
        var published = false
        let references:Set<ProjectReference> = permanentlyDelete && !entry.isDesign ? [reference,reference.designReference] : [reference]
        func rollback() {
            for move in moves.reversed() where FileManager.default.fileExists(atPath:move.trash.path) {
                try? FileManager.default.moveItem(at:move.trash,to:move.source)
            }
        }
        do {
            let result = try ProjectIndexStore.update(root:catalogueRoot,rollbackOnFailure:rollback) { index in
                guard index == expected,index.projects.contains(where:{ $0.references.contains(reference) }) else { throw Failure.changed }
                if !entry.isDesign && !permanentlyDelete {
                    let indexedDesign = index.projects.flatMap(\.references).contains { $0.library == reference.library && $0.itemID == reference.itemID && $0.kind.rawValue.hasPrefix("design") }
                    guard !indexedDesign,!FileManager.default.fileExists(atPath:designURL.path) else { throw Failure.designDependsOnSource }
                }
                try RoomPackage.coordinatedWrite(at:checked,options:.forMoving) { try FileManager.default.moveItem(at:$0,to:trash) }
                moves.append((checked,trash))
                if permanentlyDelete,!entry.isDesign,FileManager.default.fileExists(atPath:designURL.path) {
                    let design = root.appendingPathComponent("SceneEdits").appendingPathComponent(designURL.lastPathComponent)
                    for file in [design.deletingLastPathComponent(),design] {
                        let info = try file.resourceValues(forKeys:[.isSymbolicLinkKey])
                        guard info.isSymbolicLink != true,file.resolvingSymlinksInPath().standardizedFileURL.pathComponents == file.standardizedFileURL.pathComponents else { throw CocoaError(.fileWriteNoPermission) }
                    }
                    let removed = design.deletingLastPathComponent().appendingPathComponent(".removed-"+UUID().uuidString+"-"+design.lastPathComponent)
                    try RoomPackage.coordinatedWrite(at:design,options:.forMoving) { try FileManager.default.moveItem(at:$0,to:removed) }
                    moves.append((design,removed))
                }
                for i in index.projects.indices where index.projects[i].references.contains(where:references.contains) {
                    index.projects[i].references.removeAll(where:references.contains); index.projects[i].modifiedAt = Date()
                }
                for removed in references {
                    index.scanOrganization?.removeValue(forKey:removed.id); index.displayNames?.removeValue(forKey:removed.id)
                }
                index.pins?.removeAll { references.contains($0.reference) }; index.distanceChecks?.removeAll { references.contains($0.reference) }
            }
            published = true
            if permanentlyDelete {
                for move in moves { try FileManager.default.removeItem(at:move.trash) }
            }
            return result
        } catch {
            if !published {
                for move in moves.reversed() where FileManager.default.fileExists(atPath:move.trash.path) { try FileManager.default.moveItem(at:move.trash,to:move.source) }
            }
            throw error
        }
    }
}
