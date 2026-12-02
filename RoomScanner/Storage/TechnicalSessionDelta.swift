import Foundation
import CryptoKit

struct TechnicalSessionDelta: Codable {
    var schemaVersion = 1
    let timestamp: Double
    var truncated: Bool? = nil
    var alignmentVerified: Bool? = nil
    let changed: [TechnicalMeshSnapshot.Patch]
    let removed: [UUID]
    let frames: [TechnicalFrameRecord]
    let events: [TechnicalCaptureJournal.Event]
}
struct TechnicalSessionState: Codable {
    let document: TechnicalAnnotationDocument
    let alignment: TechnicalAlignmentSurvey
}

/// Hashes and serializes only changed anchor geometry. One commit record covers
/// a whole flush, so an interruption cannot publish half of a mesh delta.
actor TechnicalSessionDeltaWriter {
    private(set) var lastEncodedAnchorCount = 0
    private var hashes: [UUID:Data] = [:]
    private var lastTruncated: Bool?
    private var lastAlignment: Bool?
    private var frameKeys: Set<Data> = []
    private var eventKeys: Set<String> = []
    func append(snapshot:TechnicalMeshSnapshot,active:Set<UUID>,journal:TechnicalCaptureJournal,
                store:ScanSessionStore,id:UUID,candidates:Set<UUID>? = nil) async throws -> Int {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        var next = hashes,changed:[TechnicalMeshSnapshot.Patch] = []
        lastEncodedAnchorCount = 0
        for patch in snapshot.patches where active.contains(patch.anchorID) {
            if let candidates,!candidates.contains(patch.anchorID),hashes[patch.anchorID] != nil { continue }
            lastEncodedAnchorCount += 1
            let bytes = try encoder.encode(patch),hash = Data(SHA256.hash(data:bytes))
            if hashes[patch.anchorID] != hash { changed.append(patch); next[patch.anchorID] = hash }
        }
        let removed = hashes.keys.filter { !active.contains($0) }
        for key in removed { next.removeValue(forKey:key) }
        let encodedFrames = try journal.frames.map { ($0,Data(SHA256.hash(data:try encoder.encode($0)))) }
        let frames = encodedFrames.filter { !frameKeys.contains($0.1) }.map(\.0)
        func key(_ event:TechnicalCaptureJournal.Event) -> String { "\(event.timestamp)-\(event.kind.rawValue)-\(event.message)" }
        let events = journal.events.filter { !eventKeys.contains(key($0)) }
        guard !changed.isEmpty || !removed.isEmpty || !frames.isEmpty || !events.isEmpty ||
              lastTruncated != snapshot.truncated || lastAlignment != snapshot.alignmentVerified else { return 0 }
        let value = TechnicalSessionDelta(timestamp:snapshot.timestamp,truncated:snapshot.truncated,alignmentVerified:snapshot.alignmentVerified,changed:changed,removed:removed,frames:frames,events:events)
        let bytes = try JSONEncoder().encode(value)
        try await store.write(id,key:"mesh-delta",data:bytes)
        lastTruncated = snapshot.truncated
        lastAlignment = snapshot.alignmentVerified
        hashes = next; frameKeys.formUnion(encodedFrames.map(\.1))
        if frameKeys.count > 7200 { frameKeys = Set(encodedFrames.map(\.1)) }
        eventKeys.formUnion(events.map(key))
        if eventKeys.count > 4000 { eventKeys = Set(journal.events.map(key)) }
        return bytes.count
    }
    static func recover(store:ScanSessionStore,id:UUID,depths:[TechnicalDepthSnapshot] = []) async throws -> TechnicalCaptureJournal {
        var patches:[UUID:TechnicalMeshSnapshot.Patch] = [:],journal = TechnicalCaptureJournal(),time = 0.0
        var truncated = true, verified = false
        let entries = try await store.entries(id).filter { $0.key == "mesh-delta" }
        for entry in entries {
            let delta = try JSONDecoder().decode(TechnicalSessionDelta.self,from:await store.payload(id,entry:entry))
            guard delta.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
            for removed in delta.removed { patches.removeValue(forKey:removed) }
            for patch in delta.changed { patches[patch.anchorID] = patch }
            for frame in delta.frames { journal.append(frame) }
            for event in delta.events { journal.append(event) }
            // Older checkpoints did not record completeness or verification.
            truncated = delta.truncated ?? true
            verified = delta.alignmentVerified ?? false
            time = delta.timestamp
        }
        // Append the final mesh last so older depth frames cannot evict it.
        for depth in depths {
            guard journal.append(depth) else { throw CocoaError(.fileWriteOutOfSpace) }
        }
        if !patches.isEmpty {
            guard journal.append(.init(timestamp:time,patches:patches.values.sorted { $0.anchorID.uuidString < $1.anchorID.uuidString },alignmentVerified:verified,truncated:truncated)) else { throw CocoaError(.fileReadTooLarge) }
        }
        try journal.validate(); return journal
    }
}
