import XCTest
@testable import RoomScanner

final class ObservedPlaneFitTests:XCTestCase {
    func testClosestIntersectionRetainsObliquePlanesAndRejectsUnsupportedMovement() throws {
        func plane(_ origin:TechnicalPoint3,_ normal:TechnicalPoint3) -> ObservedPlaneFit.Plane {
            .init(origin:origin,normal:normal,maximumResidual:0,inlierCount:4)
        }
        let floor = plane(.init(x:0,y:0,z:0),.init(x:0,y:1,z:0))
        let wall = plane(.init(x:0,y:0,z:0),.init(x:0,y:0,z:1))
        let side = plane(.init(x:0.01,y:0,z:0),.init(x:1,y:0,z:0))
        let point = try XCTUnwrap(ObservedPlaneFit.closestIntersection(to:.init(x:0,y:0.005,z:0.005),planes:[floor,wall,side],maximumMovement:0.02))
        XCTAssertEqual(point,.init(x:0.01,y:0,z:0))
        let repeated = try XCTUnwrap(ObservedPlaneFit.closestIntersection(to:.init(x:0,y:0.005,z:0.005),planes:[floor,wall,side,floor,wall],maximumMovement:0.02))
        XCTAssertEqual(repeated,point)
        XCTAssertNil(ObservedPlaneFit.closestIntersection(to:.init(x:1,y:1,z:1),planes:[floor,wall,side],maximumMovement:0.02))
        let parallel = plane(.init(x:0,y:0.01,z:0),.init(x:0,y:1,z:0))
        XCTAssertNil(ObservedPlaneFit.closestIntersection(to:.init(x:0,y:0.005,z:0),planes:[floor,parallel],maximumMovement:0.02))
        let angle = 20 * Double.pi/180
        let oblique = plane(.init(x:0,y:0,z:0),.init(x:sin(angle),y:0,z:cos(angle)))
        let seed = TechnicalPoint3(x:0.1,y:0.005,z:-0.1*tan(angle))
        let retained = try XCTUnwrap(ObservedPlaneFit.closestIntersection(to:seed,planes:[floor,oblique],maximumMovement:0.02))
        XCTAssertEqual(retained.x,seed.x,accuracy:1e-10)
        XCTAssertEqual(retained.z,seed.z,accuracy:1e-10)
        XCTAssertEqual(retained.y,0,accuracy:1e-10)
    }
    private func depthFrame(reference:UUID,time:Double,depthValue:Float = 2,translation:TechnicalPoint3 = .init(x:0,y:0,z:0),confidence:[UInt8]? = nil) throws -> RegisteredDepthPlaneRefinement.Frame {
        let pose:[Double] = [1,0,0,0,0,1,0,0,0,0,1,0,translation.x,translation.y,translation.z,1],k:[Double] = [4,0,0,0,4,0,4,4,1]
        let depth = TechnicalDepthSnapshot(timestamp:time,width:8,height:8,imageWidth:8,imageHeight:8,
            cameraTransform:pose,intrinsics:k,depthMetres:Array(repeating:depthValue,count:64),confidence:confidence ?? Array(repeating:2,count:64),alignmentVerified:false)
        let calibration = try SurveyPhotoCalibration(sourceWidth:8,sourceHeight:8,encodedWidth:8,encodedHeight:8,sourceIntrinsics:k,exifOrientation:1)
        let evidence = CaptureFrameEvidence(captureID:reference,timestamp:time,tracking:.normal,purpose:.reconstruction)
        let photo = TechnicalCaptureKeyframe(id:UUID(),jpegData:Data([0xff,0xd8,0xff,0xd9]),jpegWidth:8,jpegHeight:8,depth:depth,calibration:calibration,frameEvidence:evidence)
        let corners:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:1,z:0),.init(x:1,y:1,z:0)]
        return .init(keyframe:photo,surfaceMask:Array(repeating:true,count:64),referenceID:reference,matches:corners.map {
            .init(survey:.init(x:$0.x+translation.x,y:$0.y+translation.y,z:$0.z+translation.z),architecture:$0)
        })
    }
    func testDepthRefinementAppliesCameraPoseAndReferenceRegistrationExactlyOnce() throws {
        let reference = UUID(),first = try depthFrame(reference:reference,time:1)
        let second = try depthFrame(reference:reference,time:2,translation:.init(x:7,y:-2,z:3))
        let proposal = try RegisteredDepthPlaneRefinement.propose([first,second])
        XCTAssertEqual(proposal.sampleCount,128)
        XCTAssertEqual(proposal.plane.inlierCount,128)
        XCTAssertEqual(proposal.plane.signedDistance(.init(x:0,y:0,z:-2)),0,accuracy:1e-10)
        XCTAssertLessThan(proposal.plane.maximumResidual,1e-10)
    }
    func testRawDepthConfidenceIsFilteredRatherThanConvertedToAccuracyWeights() throws {
        let reference = UUID()
        let confidence = (0..<64).map { UInt8($0%4) }
        let first = try depthFrame(reference:reference,time:1,confidence:confidence)
        let second = try depthFrame(reference:reference,time:2,confidence:confidence)
        let high = try RegisteredDepthPlaneRefinement.propose([first,second])
        XCTAssertEqual(high.sampleCount,32) // only native level 2; level 3 is invalid
        let medium = try RegisteredDepthPlaneRefinement.propose([first,second],minimumConfidence:1)
        XCTAssertEqual(medium.sampleCount,64)
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second],minimumConfidence:0))
    }
    func testRegisteredDepthRefinementUsesMasksAndRetainsOriginalEvidence() throws {
        let reference = UUID()
        let first = try depthFrame(reference:reference,time:1)
        var second = try depthFrame(reference:reference,time:2,depthValue:2.02);second.weight = 0.01
        for i in 0..<16 { second.surfaceMask[i] = false }
        let before = try RoomPackage.encoder.encode([first.keyframe,second.keyframe])
        let proposal = try RegisteredDepthPlaneRefinement.propose([first,second])
        XCTAssertEqual(proposal.sampleCount,112)
        XCTAssertEqual(proposal.samplesPerFrame[second.keyframe.id],48)
        XCTAssertLessThan(abs(proposal.plane.signedDistance(.init(x:0,y:0,z:-2))),0.001)
        XCTAssertEqual(proposal.registrationResiduals.count,2)
        let reversed = try RegisteredDepthPlaneRefinement.propose([second,first])
        XCTAssertEqual(reversed.plane.origin,proposal.plane.origin)
        XCTAssertEqual(reversed.plane.normal,proposal.plane.normal)
        XCTAssertEqual(try RoomPackage.encoder.encode([first.keyframe,second.keyframe]),before)
    }
    func testDepthRefinementRejectsBorrowedFramesAndMissingRegistration() throws {
        let reference = UUID(),first = try depthFrame(reference:reference,time:1)
        var second = try depthFrame(reference:reference,time:2)
        second.matches = []
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second]))
        second = try depthFrame(reference:reference,time:1)
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second]))
        second = try depthFrame(reference:reference,time:2);second.keyframe.frameEvidence = nil
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second]))
        second = try depthFrame(reference:reference,time:2);second.surfaceMask = Array(repeating:false,count:64)
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second]))
        second = try depthFrame(reference:reference,time:2);second.referenceID = UUID()
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second]))
    }
    func testConflictingDepthPlanesDoNotBecomeOneWeightedWall() throws {
        let reference = UUID(),first = try depthFrame(reference:reference,time:1)
        var second = try depthFrame(reference:reference,time:2,depthValue:3)
        second.weight = 0.01
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose([first,second])) { error in
            switch error {
            case RegisteredDepthPlaneRefinement.Failure.unsupportedPlane:break
            default:XCTFail("Expected contradictory planes to remain unresolved: \(error)")
            }
        }
    }
    func testAgreeingMajorityCannotDiscardAnEntireConflictingDepthFrame() throws {
        let reference = UUID()
        let frames = try (1...8).map { index in
            try depthFrame(reference:reference,time:Double(index),depthValue:index == 8 ? 3 : 2)
        }
        let original = try RoomPackage.encoder.encode(frames.map(\.keyframe))
        XCTAssertThrowsError(try RegisteredDepthPlaneRefinement.propose(frames))
        XCTAssertEqual(try RoomPackage.encoder.encode(frames.map(\.keyframe)),original)
    }
    func testCancelledDepthRefinementProducesNoProposal() async throws {
        let reference = UUID(),first = try depthFrame(reference:reference,time:1),second = try depthFrame(reference:reference,time:2)
        let task = Task {
            withUnsafeCurrentTask {$0?.cancel()}
            return try RegisteredDepthPlaneRefinement.propose([first,second])
        }
        do { _ = try await task.value;XCTFail("Cancelled refinement must not produce geometry") }
        catch is CancellationError {} catch { XCTFail("Expected cancellation: \(error)") }
    }
    func testNoisyObservedSlopeRejectsOutlierAndProjectsOntoFittedPlane() throws {
        var points:[TechnicalPoint3] = []
        for x in 0..<5 { for z in 0..<5 {
            points.append(.init(x:Double(x),y:1+Double(x)*0.5+(z%2 == 0 ? 0.003 : -0.003),z:Double(z)))
        } }
        points.append(.init(x:2,y:5,z:2))
        let fit = try XCTUnwrap(ObservedPlaneFit.fit(points))
        XCTAssertEqual(fit.inlierCount,25)
        XCTAssertLessThan(fit.maximumResidual,0.01)
        let projected = fit.project(.init(x:2,y:2.01,z:1))
        XCTAssertEqual(projected.y,1+0.5*projected.x,accuracy:0.01)
        XCTAssertEqual(fit.signedDistance(projected),0,accuracy:1e-8)
        XCTAssertEqual(try XCTUnwrap(ObservedPlaneFit.fit(points)).normal,fit.normal)
    }
    func testCollinearAndNonFiniteEvidenceCannotInventSurface() {
        XCTAssertNil(ObservedPlaneFit.fit((0..<10).map { .init(x:Double($0),y:0,z:0) }))
        XCTAssertNil(ObservedPlaneFit.fit([.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:.nan,z:1)]))
    }
    func testWeightedFitReducesKnownSyntheticBiasWithoutRelaxingOutlierGate() throws {
        var points:[TechnicalPoint3] = [],weights:[Double] = []
        for x in 0..<5 { for z in 0..<5 {
            // Same spatial support from two simulated observations. One has a
            // known 20 mm bias and low relative weight; this is not field data.
            let px = Double(x),pz = Double(z)
            points.append(.init(x:px,y:1+px*0.5,z:pz));weights.append(1)
            points.append(.init(x:px,y:1+px*0.5+0.02,z:pz));weights.append(0.01)
        } }
        points.append(.init(x:2,y:8,z:2));weights.append(1)
        let baseline = try XCTUnwrap(ObservedPlaneFit.fit(points))
        let refined = try XCTUnwrap(ObservedPlaneFit.fit(points,weights:weights))
        let truth = TechnicalPoint3(x:2,y:2,z:2)
        print("Synthetic plane distance only: baseline=\(abs(baseline.signedDistance(truth))) weighted=\(abs(refined.signedDistance(truth))) metres; not physical accuracy")
        XCTAssertLessThan(abs(refined.signedDistance(truth)),abs(baseline.signedDistance(truth))*0.1)
        XCTAssertEqual(refined.inlierCount,50)
        XCTAssertLessThan(refined.maximumResidual,0.03)
        XCTAssertEqual(try XCTUnwrap(ObservedPlaneFit.fit(points,weights:weights)).normal,refined.normal)
        // Uniform weights reproduce the existing unweighted path.
        let uniform = try XCTUnwrap(ObservedPlaneFit.fit(points,weights:Array(repeating:1,count:points.count)))
        XCTAssertEqual(uniform.origin,baseline.origin);XCTAssertEqual(uniform.normal,baseline.normal)
    }
    func testInvalidWeightsAndConcentratedCollinearSupportCannotInventPlane() {
        let points:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:0,y:0,z:1)]
        for weights in [[1,1],[1,1,0],[1,1,Double.nan],[1,1,2]] {
            XCTAssertNil(ObservedPlaneFit.fit(points,weights:weights))
        }
        XCTAssertNil(ObservedPlaneFit.fit((0..<10).map {.init(x:Double($0),y:0,z:0)},weights:Array(repeating:1,count:10)))
        XCTAssertNil(ObservedPlaneFit.fit(Array(repeating:points[0],count:4001)))
    }
}
