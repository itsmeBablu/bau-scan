import XCTest
@testable import RoomScanner

final class ArchitecturalCapturePolicyTests:XCTestCase {
    func testFreshPreferencesAreOffAndSupportNeverEnablesTheExperimentByItself() throws {
        let name = UUID().uuidString,preferences = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { preferences.removePersistentDomain(forName:name) }
        let policy = ArchitecturalCapturePolicy(preferences:preferences)
        XCTAssertFalse(policy.meshRequested)
        XCTAssertFalse(policy.classifiedMeshEnabled(supported:true))
        XCTAssertFalse(policy.classifiedMeshEnabled(supported:false))
    }
    func testPolicySnapshotDoesNotChangeWhenPreferencesChangeDuringCapture() throws {
        let name = UUID().uuidString,preferences = try XCTUnwrap(UserDefaults(suiteName:name))
        defer { preferences.removePersistentDomain(forName:name) }
        let baseline = ArchitecturalCapturePolicy(preferences:preferences)
        preferences.set(true,forKey:ArchitecturalCapturePolicy.meshPreferenceKey)
        let nextSession = ArchitecturalCapturePolicy(preferences:preferences)
        XCTAssertFalse(baseline.meshRequested)
        XCTAssertTrue(nextSession.classifiedMeshEnabled(supported:true))
        XCTAssertFalse(nextSession.classifiedMeshEnabled(supported:false))
        preferences.set(false,forKey:ArchitecturalCapturePolicy.meshPreferenceKey)
        XCTAssertTrue(nextSession.meshRequested)
    }
}
