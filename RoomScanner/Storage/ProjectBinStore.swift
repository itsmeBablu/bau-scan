import Foundation

/// Independent retention journal. Native scan/project formats are not modified.
enum ProjectBinStore {
    static let retention:TimeInterval = 5*24*60*60
    struct Item:Codable,Identifiable {
        var schemaVersion = 1
        let id:UUID
        let deletedAt:Date
        let expiresAt:Date
        let snapshot:ProjectIndex
        let files:[File]
        var state:String
        var name:String { snapshot.projects.map(\.name).joined(separator:", ") }
    }
    struct File:Codable { let library:String; let path:String }
    private static func folder(_ root:URL) throws -> URL { try ProjectPayload.checked("ProjectBin",root:root) }
    private static func location(_ id:UUID,root:URL) throws -> URL { try folder(root).appendingPathComponent(id.uuidString+".projectbin") }
    private static func save(_ item:Item,root:URL) throws {
        let file = try location(item.id,root:root)
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try ProjectPayload.encode(item).write(to:file,options:.atomic)
    }
    private static func paths(_ file:File,item:Item,roots:[String:URL],root:URL) throws -> (URL,URL) {
        let allowed = Set(item.snapshot.projects.flatMap(\.references).map(ProjectPayload.path)+item.snapshot.projects.map { "Projects/\($0.id.uuidString)" })
        guard allowed.contains(file.path),["catalogue","local","icloud"].contains(file.library),
              let base = file.library == "catalogue" ? root : roots[file.library] else { throw CocoaError(.fileReadNoPermission) }
        let target = try ProjectPayload.checked(file.path,root:base)
        let retained = target.deletingLastPathComponent().appendingPathComponent(".project-bin-"+item.id.uuidString+"-"+target.lastPathComponent)
        guard retained.resolvingSymlinksInPath().standardizedFileURL == retained.standardizedFileURL else { throw CocoaError(.fileReadNoPermission) }
        return (target,retained)
    }
    @discardableResult static func move(index:ProjectIndex,roots:[String:URL],root:URL,projectID:UUID? = nil,now:Date = Date(),
                                        rename:((URL,URL)throws->Void)? = nil) throws -> UUID {
        let id = UUID(),fm = FileManager.default
        let ids = Set(index.projects.filter { projectID == nil || $0.id == projectID }.map(\.id))
        guard !ids.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        let snapshot = try ProjectPayload.subset(index,ids:ids)
        var moved:[(URL,URL)] = []
        let moveFile = rename ?? { try fm.moveItem(at:$0,to:$1) }
        func rollback() { for (target,retained) in moved.reversed() where fm.fileExists(atPath:retained.path) { try? fm.moveItem(at:retained,to:target) } }
        var journal:Item?
        do {
            _ = try ProjectIndexStore.update(root:root,rollbackOnFailure:rollback) { current in
                guard current == index else { throw CocoaError(.fileWriteUnknown) }
                let targets = try ProjectPrivacyStore.deletionTargets(index:index,roots:roots,catalogueRoot:root,projectID:projectID)
                let candidates = [("catalogue",root)]+roots.sorted(by:{ $0.key < $1.key }).map { ($0.key,$0.value) }
                let records = try targets.filter { fm.fileExists(atPath:$0.path) }.map { target -> File in
                    guard let match = candidates.first(where:{ target.path.hasPrefix($0.1.resolvingSymlinksInPath().standardizedFileURL.path+"/") }) else { throw CocoaError(.fileReadNoPermission) }
                    return File(library:match.0,path:String(target.path.dropFirst(match.1.resolvingSymlinksInPath().standardizedFileURL.path.count+1)))
                }
                let item = Item(id:id,deletedAt:now,expiresAt:now.addingTimeInterval(retention),snapshot:snapshot,files:records,state:"prepared")
                try save(item,root:root); journal = item
                for record in records {
                    let (target,retained) = try paths(record,item:item,roots:roots,root:root)
                    guard !fm.fileExists(atPath:retained.path) else { throw CocoaError(.fileWriteFileExists) }
                    try RoomPackage.coordinatedWrite(at:target,options:.forMoving) { try moveFile($0,retained) }
                    moved.append((target,retained))
                }
                let refs = Set(snapshot.projects.flatMap(\.references))
                current.projects.removeAll { ids.contains($0.id) }
                current.pins?.removeAll { ids.contains($0.projectID) }; current.distanceChecks?.removeAll { ids.contains($0.projectID) }
                let retained = Set(current.projects.flatMap(\.references).map(\.id))
                let removed = Set(refs.map(\.id)).subtracting(retained)
                current.displayNames = current.displayNames?.filter { !removed.contains($0.key) }
                current.scanOrganization = current.scanOrganization?.filter { !removed.contains($0.key) }
            }
        } catch { rollback(); throw error }
        if var item = journal { item.state = "stored"; try save(item,root:root) }
        return id
    }
    static func list(root:URL,roots:[String:URL]) throws -> [Item] {
        let directory = try folder(root),fm = FileManager.default
        guard fm.fileExists(atPath:directory.path) else { return [] }
        var result:[Item] = []
        _ = try ProjectIndexStore.update(root:root) { current in
            for file in try fm.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil).sorted(by:{ $0.path < $1.path }) where file.pathExtension == "projectbin" {
                let data = try SafePackageRead.data(file,root:directory,maximum:16*1_048_576,preflight:false)
                var item = try JSONDecoder().decode(Item.self,from:data)
                try item.snapshot.validate()
                guard item.schemaVersion == 1,file.deletingPathExtension().lastPathComponent == item.id.uuidString,
                      item.deletedAt.timeIntervalSince1970.isFinite,item.expiresAt == item.deletedAt.addingTimeInterval(retention),
                      ["prepared","stored","restoring","purging"].contains(item.state),item.files.count <= 100_000 else { throw CocoaError(.fileReadCorruptFile) }
                guard !item.snapshot.projects.isEmpty,Set(item.files.map { $0.library+":"+$0.path }).count == item.files.count else { throw CocoaError(.fileReadCorruptFile) }
                let ids = Set(item.snapshot.projects.map(\.id)),present = Set(current.projects.map(\.id)).intersection(ids)
                let pairs = try item.files.map { try paths($0,item:item,roots:roots,root:root) }
                if item.state == "prepared",present == ids {
                    for (target,retained) in pairs where fm.fileExists(atPath:retained.path) {
                        guard !fm.fileExists(atPath:target.path) else { throw CocoaError(.fileWriteFileExists) }
                        try fm.moveItem(at:retained,to:target)
                    }
                    try fm.removeItem(at:file); continue
                }
                if item.state == "restoring",present == ids {
                    guard pairs.allSatisfy({ fm.fileExists(atPath:$0.0.path) && !fm.fileExists(atPath:$0.1.path) }) else { throw CocoaError(.fileReadCorruptFile) }
                    try fm.removeItem(at:file); continue
                }
                if item.state == "restoring",present.isEmpty {
                    for (target,retained) in pairs where fm.fileExists(atPath:target.path) {
                        guard !fm.fileExists(atPath:retained.path) else { throw CocoaError(.fileWriteFileExists) }
                        try fm.moveItem(at:target,to:retained)
                    }
                    item.state = "stored"; try save(item,root:root)
                }
                if item.state == "prepared",present.isEmpty { item.state = "stored"; try save(item,root:root) }
                guard present.isEmpty else { throw CocoaError(.fileWriteFileExists) }
                result.append(item)
            }
        }
        return result.sorted { $0.deletedAt > $1.deletedAt }
    }
    static func restore(_ id:UUID,root:URL,roots:[String:URL],now:Date = Date()) throws {
        guard var item = try list(root:root,roots:roots).first(where:{ $0.id == id }),item.state == "stored",now < item.expiresAt else { throw CocoaError(.fileNoSuchFile) }
        let fm = FileManager.default
        var moved:[(URL,URL)] = []
        func rollback() { for (target,retained) in moved.reversed() { try? fm.moveItem(at:target,to:retained) } }
        _ = try ProjectIndexStore.update(root:root,rollbackOnFailure:rollback) { current in
            var merged = current
            if item.snapshot.projects.contains(where:\.isUnsorted),let unsorted = merged.projects.first(where:\.isUnsorted) {
                guard unsorted.references.isEmpty,unsorted.notes.isEmpty,unsorted.details == nil else { throw CocoaError(.fileWriteFileExists) }
                merged.projects.removeAll(where:\.isUnsorted)
            }
            try ProjectPayload.merge(item.snapshot,into:&merged)
            let pairs = try item.files.map { try paths($0,item:item,roots:roots,root:root) }
            guard pairs.allSatisfy({ !fm.fileExists(atPath:$0.0.path) && fm.fileExists(atPath:$0.1.path) }) else { throw CocoaError(.fileWriteFileExists) }
            item.state = "restoring"; try save(item,root:root)
            for (target,retained) in pairs {
                try fm.moveItem(at:retained,to:target); moved.append((target,retained))
            }
            current = merged
        }
        try fm.removeItem(at:location(id,root:root))
    }
    static func purgeExpired(root:URL,roots:[String:URL],now:Date = Date()) throws {
        let items = try list(root:root,roots:roots)
        for var item in items where now >= item.expiresAt {
            _ = try ProjectIndexStore.update(root:root) { current in
                guard Set(current.projects.map(\.id)).isDisjoint(with:item.snapshot.projects.map(\.id)) else { throw CocoaError(.fileWriteFileExists) }
                if item.state != "purging" {
                    let retained = try item.files.map { try paths($0,item:item,roots:roots,root:root).1 }
                    guard retained.allSatisfy({ FileManager.default.fileExists(atPath:$0.path) }) else { throw CocoaError(.fileNoSuchFile) }
                }
                item.state = "purging"; try save(item,root:root)
                for record in item.files {
                    let (_,retained) = try paths(record,item:item,roots:roots,root:root)
                    if FileManager.default.fileExists(atPath:retained.path) { try FileManager.default.removeItem(at:retained) }
                }
                try FileManager.default.removeItem(at:location(item.id,root:root))
            }
        }
    }
}
