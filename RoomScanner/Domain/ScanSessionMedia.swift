import Foundation

struct PersistedRoom: Codable {
    let scan: ScanInput
    let raw: Data
    let partial: Bool
    var thumbnail: Data? = nil
}

/// Deterministic identity-based recovery of separate RoomPlan results. A newer
/// partial room with a different ID remains evidence, not an obsolete snapshot.
enum RoomDraftResolution {
    enum Failure:Error { case duplicateIdentity,invalidFinal,tooManyRooms }
    static func merging(snapshots:[PersistedRoom],finalized:[PersistedRoom]) throws -> [PersistedRoom] {
        guard snapshots.count <= 100,finalized.count <= 100 else { throw Failure.tooManyRooms }
        guard Set(snapshots.map { $0.scan.id }).count == snapshots.count,
              Set(finalized.map { $0.scan.id }).count == finalized.count else { throw Failure.duplicateIdentity }
        guard finalized.allSatisfy({ !$0.partial }) else { throw Failure.invalidFinal }
        var result = Dictionary(uniqueKeysWithValues:snapshots.map { ($0.scan.id,$0) })
        for value in finalized {
            // A durably processed complete checkpoint already owns this room;
            // do not rewrite it with a freshly reprocessed version of raw data.
            if result[value.scan.id]?.partial == false { continue }
            var value = value;value.thumbnail = value.thumbnail ?? result[value.scan.id]?.thumbnail
            result[value.scan.id] = value
        }
        guard result.count <= 100 else { throw Failure.tooManyRooms }
        return result.values.sorted { $0.scan.id.uuidString < $1.scan.id.uuidString }
    }
}

struct ScanVoiceMedia: Codable {
    let note: ARNote
    let audio: Data?
    let pose: [Double]?
    let capturedAt: Date
}
struct ScanPhotoMedia: Codable {
    let photo: SurveyPhoto
    let jpeg: Data
    var level: Int? = nil
}
