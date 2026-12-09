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
