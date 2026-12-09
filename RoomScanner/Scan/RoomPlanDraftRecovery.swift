#if os(iOS) && canImport(RoomPlan)
import Foundation
import RoomPlan

/// Reprocess the retained opaque final result after a terminated app. This
/// adapter keeps RoomPlan out of storage/domain and never changes draft bytes.
enum RoomPlanDraftRecovery {
    enum Failure:Error { case tooManyFinalResults }

    static func rooms(sessionID:UUID,store:ScanSessionStore,snapshots:[PersistedRoom]) async throws -> [PersistedRoom] {
        let raw = try await store.latestValues(sessionID,prefix:"roomplan-final-")
        guard !raw.isEmpty else { return snapshots }
        guard raw.count <= 100 else { throw Failure.tooManyFinalResults }
        var finalized:[PersistedRoom] = []
        for artifact in raw {
            try Task.checkCancellation()
            let data = try JSONDecoder().decode(CapturedRoomData.self,from:artifact.data)
            let room = try await RoomBuilder(options:[.beautifyObjects]).capturedRoom(from:data)
            try Task.checkCancellation()
            finalized.append(try PersistedRoom(scan:CapturedRoomAdapter.scanInput(from:room),raw:CapturedRoomAdapter.encode(room),partial:false))
        }
        // Distinct completed rooms are expected after optional Room Done/Next
        // Room. Duplicate final IDs remain ambiguous; never select by key order.
        return try RoomDraftResolution.merging(snapshots:snapshots,finalized:finalized)
    }
}
#endif
