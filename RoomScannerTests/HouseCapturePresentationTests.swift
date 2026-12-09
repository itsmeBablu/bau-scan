#if canImport(RoomPlan)
import XCTest
import RoomPlan
import ARKit
@testable import RoomScanner

final class HouseCapturePresentationTests:XCTestCase {
    @MainActor func testExperimentalMeshConfigurationRequiresOptInAndNeverStartsTheSession() {
        let baseline = ScanCoordinator(mode:.house,capturePolicy:.init(meshRequested:false))
        XCTAssertEqual(baseline.initialTrackingConfiguration().sceneReconstruction,.none)
        XCTAssertEqual(baseline.state,.idle)
        XCTAssertNil(baseline.arSession.currentFrame)
        let experiment = ScanCoordinator(mode:.house,capturePolicy:.init(meshRequested:true))
        let enabled = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
        XCTAssertEqual(experiment.initialTrackingConfiguration().sceneReconstruction,enabled ? .meshWithClassification : .none)
        XCTAssertEqual(experiment.state,.idle)
        baseline.stop();experiment.stop()
    }
    @MainActor func testCustomCameraSharesOnlyItsCoordinatorsSessionWithoutStartingCapture() {
        let session = ARSession(),scanner = ScanCoordinator(mode:.house,arSession:session)
        XCTAssertTrue(scanner.captureSession.arSession === session)
        XCTAssertTrue(scanner.captureViewport.session === session)
        XCTAssertFalse(scanner.captureViewport.automaticallyConfigureSession)
        XCTAssertEqual(scanner.state,.idle)
        let second = ScanCoordinator(mode:.house)
        XCTAssertFalse(second.arSession === scanner.arSession)
        scanner.stop();second.stop()
    }
    @MainActor func testRetryCannotStartAnIdleOrDismissedScanner() {
        for mode in [ScanMode.room,.house] {
            let scanner = ScanCoordinator(mode:mode)
            XCTAssertFalse(scanner.canRetryFinish)
            scanner.retryFinish()
            XCTAssertEqual(scanner.state,.idle)
            scanner.cancel()
            let cancelled = scanner.state
            scanner.retryFinish()
            XCTAssertEqual(scanner.state,cancelled)
            XCTAssertFalse(scanner.canRetryFinish)
            scanner.stop()
        }
    }
}
#endif
