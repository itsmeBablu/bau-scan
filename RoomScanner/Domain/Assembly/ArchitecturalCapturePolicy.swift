import Foundation

/// A next-session preference, not part of any scan/package schema. Merely
/// enabling an experiment never establishes coverage or measurement accuracy.
struct ArchitecturalCapturePolicy {
    static let meshPreferenceKey = "scan.experimentalArchitecturalMesh"
    let meshRequested:Bool
    init(meshRequested:Bool) { self.meshRequested = meshRequested }
    init(preferences:UserDefaults = .standard) {
        meshRequested = preferences.object(forKey:Self.meshPreferenceKey) as? Bool ?? false
    }
    func classifiedMeshEnabled(supported:Bool) -> Bool { meshRequested && supported }
}

extension ArchitecturalCapturePolicy {
    /// A transient workload budget, not capture coverage or accuracy. Native
    /// RoomPlan callbacks/checkpoints continue even when passive work is skipped.
    struct CoverageCadence {
        private var lastTimestamp:Double?
        private var lastRoomID:UUID?
        private var lastTrackingStable:Bool?
        mutating func allows(timestamp:Double,roomID:UUID,trackingStable:Bool,force:Bool = false) -> Bool {
            guard timestamp.isFinite,timestamp>=0 else { return false }
            if !force,lastRoomID == roomID,lastTrackingStable == trackingStable,
               let lastTimestamp,timestamp>=lastTimestamp,timestamp-lastTimestamp<0.25 { return false }
            lastTimestamp = timestamp;lastRoomID = roomID;lastTrackingStable = trackingStable
            return true
        }
    }
}
