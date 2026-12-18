import XCTest
@testable import RoomScanner

final class ArchitecturalCapturePolicyTests:XCTestCase {
    func testPassiveCoverageWorkIsBoundedWithoutDelayingTrackingOrRoomChanges() {
        var cadence = ArchitecturalCapturePolicy.CoverageCadence()
        let room = UUID()
        let allowed = (0..<60).filter {cadence.allows(timestamp:Double($0)/60,roomID:room,trackingStable:true)}
        XCTAssertEqual(allowed,[0,15,30,45])
        XCTAssertTrue(cadence.allows(timestamp:1,roomID:room,trackingStable:true))
        XCTAssertTrue(cadence.allows(timestamp:1.01,roomID:room,trackingStable:false))
        XCTAssertFalse(cadence.allows(timestamp:1.02,roomID:room,trackingStable:false))
        XCTAssertTrue(cadence.allows(timestamp:1.03,roomID:room,trackingStable:true))
        XCTAssertTrue(cadence.allows(timestamp:1.04,roomID:UUID(),trackingStable:true))
    }
    func testCoverageCadenceInvalidFramesDoNotPoisonNextUpdateAndMeshChangeCanForceReview() {
        var cadence = ArchitecturalCapturePolicy.CoverageCadence()
        let room = UUID()
        XCTAssertFalse(cadence.allows(timestamp:.nan,roomID:room,trackingStable:true))
        XCTAssertFalse(cadence.allows(timestamp:-1,roomID:room,trackingStable:true))
        XCTAssertTrue(cadence.allows(timestamp:20,roomID:room,trackingStable:true))
        XCTAssertFalse(cadence.allows(timestamp:20,roomID:room,trackingStable:true))
        XCTAssertTrue(cadence.allows(timestamp:20.01,roomID:room,trackingStable:true,force:true))
        XCTAssertTrue(cadence.allows(timestamp:0,roomID:room,trackingStable:true))
    }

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
