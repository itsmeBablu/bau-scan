#if canImport(RoomPlan)
import XCTest
import RoomPlan
import ARKit
import simd
@testable import RoomScanner

final class HouseCapturePresentationTests:XCTestCase {
    @MainActor func testOnlyOpaqueArchiveEncodingFailureAllowsFinalRoomProcessing() {
        XCTAssertTrue(ScanCoordinator.canProcessAfterRawArchiveFailure(CocoaError(.coderInvalidValue)))
        for code:CocoaError.Code in [.fileWriteOutOfSpace,.fileWriteNoPermission,.fileWriteUnknown,.fileReadCorruptFile] {
            XCTAssertFalse(ScanCoordinator.canProcessAfterRawArchiveFailure(CocoaError(code)))
        }
        XCTAssertFalse(ScanCoordinator.canProcessAfterRawArchiveFailure(NSError(domain:"Other",code:CocoaError.Code.coderInvalidValue.rawValue)))
    }
    @MainActor func testExperimentalMeshConfigurationRequiresOptInAndNeverStartsTheSession() {
        let baseline = ScanCoordinator(mode:.house,capturePolicy:.init(meshRequested:false))
        XCTAssertEqual(baseline.initialTrackingConfiguration().sceneReconstruction,[])
        XCTAssertEqual(baseline.state,.idle)
        XCTAssertNil(baseline.arSession.currentFrame)
        let experiment = ScanCoordinator(mode:.house,capturePolicy:.init(meshRequested:true))
        let enabled = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
        XCTAssertEqual(experiment.initialTrackingConfiguration().sceneReconstruction,enabled ? .meshWithClassification : [])
        XCTAssertEqual(experiment.state,.idle)
        baseline.stop();experiment.stop()
    }
    @MainActor func testNativeCaptureViewSharesOnlyItsCoordinatorsSessionWithoutStartingCapture() {
        let session = ARSession(),scanner = ScanCoordinator(mode:.house,arSession:session)
        XCTAssertTrue(scanner.captureSession.arSession === scanner.arSession)
        if RoomCaptureSession.isSupported { XCTAssertTrue(scanner.arSession === session) }
        XCTAssertTrue(scanner.captureView.captureSession === scanner.captureSession)
        XCTAssertTrue(scanner.captureView.isModelEnabled)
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
