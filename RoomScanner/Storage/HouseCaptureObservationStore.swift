import Foundation

/// Independent, reversible planning evidence. Never rewrites structure.json or
/// structure-apple.json, nor replaces the user's Studio design or packaged media.
enum HouseCaptureObservationStore {
    static let filename = "capture-observations.json"
    static func read(in package:URL) throws -> CaptureObservationRecovery.Report? {
        let file = package.appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath:file.path) else { return nil }
        return try RoomPackage.coordinatedRead(at:file) { file in
            try JSONDecoder().decode(CaptureObservationRecovery.Report.self,from:SafePackageRead.data(file,root:package,maximum:2*1_048_576,preflight:false))
        }
    }
    static func retain(_ report:CaptureObservationRecovery.Report,expected:StructureInput,in package:URL) throws {
        _ = try CaptureObservationRecovery.applying(report,to:expected)
        let data = try RoomPackage.encoder.encode(report)
        guard data.count <= 2*1_048_576 else { throw CocoaError(.fileWriteOutOfSpace) }
        try RoomPackage.coordinatedWrite(at:package,options:.forMerging) { folder in
            let source = try RoomPackage.decoder.decode(StructureInput.self,from:SafePackageRead.data(folder.appendingPathComponent(FileLayout.HousePackageFile.structure),root:folder,preflight:false))
            guard source == expected else { throw CocoaError(.fileWriteUnknown) }
            let target = folder.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath:target.path) {
                _ = try SafePackageRead.fileURL(target,root:folder)
            }
            try data.write(to:target,options:.atomic)
        }
    }
    @MainActor static func recoverAvailable(id:UUID,in package:URL,sessions:ScanSessionStore? = nil) async throws {
        let existing = try read(in:package)
        if existing?.schemaVersion == 2 { return }
        guard let original = try HousePackage.readStructure(from:package),original.rooms.count == 1,
              Set(original.rooms[0].sectionLabels.filter { $0 != .unidentified }).count > 1 else { return }
        let store = try sessions ?? ScanSessionStore.local()
        let session:ScanSession
        do { session = try await store.read(id) }
        catch {
            let failure = error as NSError
            if failure.domain == NSCocoaErrorDomain && failure.code == CocoaError.fileReadNoSuchFile.rawValue { return }
            throw error
        }
        guard session.kind == .house,session.state == .completed else { return }
        let values = try await store.latestValues(id,prefix:"room-")
        try Task.checkCancellation()
        var report = try await BackgroundWork.run {
            let snapshots = try values.map { try JSONDecoder().decode(PersistedRoom.self,from:$0.data) }.filter(\.partial).map(\.scan)
            return CaptureObservationRecovery.recover(original,snapshots:snapshots).1
        }
        guard !report.surfaces.isEmpty else { return }
        if let existing { report.applied = existing.applied }
        try Task.checkCancellation()
        try await BackgroundWork.run { try retain(report,expected:original,in:package) }
    }
    static func setApplied(_ applied:Bool,in package:URL) throws {
        guard var report = try read(in:package),let original = try HousePackage.readStructure(from:package) else { return }
        report.applied = applied; try retain(report,expected:original,in:package)
    }
}
