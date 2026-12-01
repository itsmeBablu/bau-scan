import Foundation

/// Shared, bounded project metadata/file operations for transfer and the Bin.
enum ProjectPayload {
    static let maximumBytes = 8*1_073_741_824
    static func subset(_ index:ProjectIndex,ids:Set<UUID>) throws -> ProjectIndex {
        var result = index; result.projects.removeAll { !ids.contains($0.id) }
        let refs = Set(result.projects.flatMap(\.references).map(\.id))
        result.displayNames = result.displayNames?.filter { refs.contains($0.key) }
        result.scanOrganization = result.scanOrganization?.filter { refs.contains($0.key) }
        result.pins = result.pins?.filter { ids.contains($0.projectID) }
        result.distanceChecks = result.distanceChecks?.filter { ids.contains($0.projectID) }
        try result.validate(); return result
    }
    static func local(_ index:ProjectIndex) throws -> ProjectIndex {
        try index.validate()
        var result = index
        let mapping = Dictionary(uniqueKeysWithValues:index.projects.flatMap(\.references).map { ref in
            var local = ref; local.library = "local"; return (ref.id,local)
        })
        guard Set(mapping.values).count == mapping.count else { throw CocoaError(.fileWriteFileExists) }
        for i in result.projects.indices { result.projects[i].references = result.projects[i].references.compactMap { mapping[$0.id] } }
        result.displayNames = result.displayNames.map { Dictionary(uniqueKeysWithValues:$0.compactMap { key,value in mapping[key].map { ($0.id,value) } }) }
        result.scanOrganization = result.scanOrganization.map { Dictionary(uniqueKeysWithValues:$0.compactMap { key,value in mapping[key].map { ($0.id,value) } }) }
        result.pins = result.pins?.map { value in var value = value; value.reference.library = "local"; return value }
        result.distanceChecks = result.distanceChecks?.map { value in var value = value; value.reference.library = "local"; return value }
        try result.validate(); return result
    }
    static func merge(_ incoming:ProjectIndex,into current:inout ProjectIndex) throws {
        let ids = Set(current.projects.map(\.id)),refs = Set(current.projects.flatMap(\.references))
        guard incoming.projects.allSatisfy({ !ids.contains($0.id) }),
              incoming.projects.flatMap(\.references).allSatisfy({ !refs.contains($0) }),
              !(incoming.projects.contains(where:\.isUnsorted) && current.projects.contains(where:\.isUnsorted)) else { throw CocoaError(.fileWriteFileExists) }
        current.projects += incoming.projects
        if let aliases = incoming.displayNames { current.displayNames = (current.displayNames ?? [:]).merging(aliases,uniquingKeysWith:{ _,new in new }) }
        if let organization = incoming.scanOrganization { current.scanOrganization = (current.scanOrganization ?? [:]).merging(organization,uniquingKeysWith:{ _,new in new }) }
        if let pins = incoming.pins { current.pins = (current.pins ?? [])+pins }
        if let checks = incoming.distanceChecks { current.distanceChecks = (current.distanceChecks ?? [])+checks }
        try current.validate()
    }
    static func path(_ ref:ProjectReference) -> String {
        switch ref.kind {
        case .room: return "Rooms/\(ref.itemID.uuidString).roomscan"
        case .house: return "Houses/\(ref.itemID.uuidString).housescan"
        case .technicalRoom: return "TechnicalRooms/\(ref.itemID.uuidString).technicalroom"
        case .designHouse: return "SceneEdits/house-\(ref.itemID.uuidString).json"
        case .designRoom: return "SceneEdits/room-\(ref.itemID.uuidString).json"
        case .designTechnical: return "SceneEdits/technical-\(ref.itemID.uuidString).json"
        }
    }
    static func checked(_ relative:String,root:URL) throws -> URL {
        let parts = relative.split(separator:"/",omittingEmptySubsequences:false)
        guard !parts.isEmpty,parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains(":") && !$0.contains("\\") }),
              !relative.unicodeScalars.contains(where:{ CharacterSet.controlCharacters.contains($0) }) else { throw CocoaError(.fileReadNoPermission) }
        let base = root.resolvingSymlinksInPath().standardizedFileURL
        let target = base.appendingPathComponent(relative).standardizedFileURL
        guard target.path.hasPrefix(base.path+"/"),target.resolvingSymlinksInPath().standardizedFileURL == target else { throw CocoaError(.fileReadNoPermission) }
        return target
    }
    static func copy(_ source:URL,to target:URL) throws {
        let info = try source.resourceValues(forKeys:[.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard info.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
        if info.isDirectory == true { try SafePackageRead.validate(source,entries:100_000,total:maximumBytes) }
        else { guard info.isRegularFile == true,(info.fileSize ?? Int.max) <= maximumBytes else { throw CocoaError(.fileReadTooLarge) } }
        try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
        try RoomPackage.coordinatedRead(at:source) { try FileManager.default.copyItem(at:$0,to:target) }
    }
    static func encode<T:Encodable>(_ value:T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys,.prettyPrinted]
        let data = try encoder.encode(value)
        guard data.count <= 16*1_048_576 else { throw CocoaError(.fileWriteOutOfSpace) }; return data
    }
}
