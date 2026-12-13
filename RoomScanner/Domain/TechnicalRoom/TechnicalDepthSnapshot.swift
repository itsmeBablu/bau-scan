import Foundation

struct TechnicalDepthSnapshot: Codable, Equatable {
    let timestamp: Double
    let width: Int
    let height: Int
    let imageWidth: Int
    let imageHeight: Int
    let cameraTransform: [Double]
    let intrinsics: [Double]
    /// Row-major metres. Invalid depth stays nil.
    let depthMetres: [Float?]
    let confidence: [UInt8]?
    let alignmentVerified: Bool
}

enum TechnicalDepthProjection {
    /// ARKit image pixels use X right/Y down; camera space is X right/Y up/-Z forward.
    static func cameraPoint(pixelX: Double, pixelY: Double, depthMetres: Double,
                            fx: Double, fy: Double, cx: Double, cy: Double) -> TechnicalPoint3? {
        guard [pixelX, pixelY, depthMetres, fx, fy, cx, cy].allSatisfy({ $0.isFinite }),
              depthMetres > 0, fx > 0, fy > 0 else { return nil }
        return .init(x: (pixelX - cx) * depthMetres / fx,
                     y: -(pixelY - cy) * depthMetres / fy, z: -depthMetres)
    }
}

/// Experimental registered-depth refinement. Returns a proposal only; never
/// changes captured data, a layout journal, or a measurement's validation status.
enum RegisteredDepthPlaneRefinement {
    enum Failure:Error { case invalidInput, unqualifiedFrame, insufficientSamples, unsupportedPlane }
    struct Frame {
        var keyframe:TechnicalCaptureKeyframe
        /// Explicit reviewed architectural support, in raw depth-pixel order.
        /// Furniture/background pixels must be false; this is not segmentation.
        var surfaceMask:[Bool]
        var referenceID:UUID
        var matches:[EnvelopeRegistration.Match]
        /// Relative reliability supplied by the experiment, not a probability.
        var weight:Double = 1
    }
    struct Proposal {
        var referenceID:UUID
        var plane:ObservedPlaneFit.Plane
        var sampleCount:Int
        var samplesPerFrame:[UUID:Int]
        var registrationResiduals:[UUID:Double]
    }
    static func propose(_ frames:[Frame],samplesPerFrame:Int = 256,minimumConfidence:UInt8 = 2) throws -> Proposal {
        try Task.checkCancellation()
        guard (2...8).contains(frames.count),(16...500).contains(samplesPerFrame),(1...2).contains(minimumConfidence),
              Set(frames.map {$0.keyframe.id}).count == frames.count,
              Set(frames.map(\.referenceID)).count == 1,
              frames.reduce(0,{$0+$1.keyframe.estimatedBytes}) <= 64*1_048_576 else { throw Failure.invalidInput }
        var points:[TechnicalPoint3] = [],weights:[Double] = [],counts:[UUID:Int] = [:],residuals:[UUID:Double] = [:]
        var frameKeys = Set<String>()
        var frameRanges:[Range<Int>] = []
        for frame in frames.sorted(by:{$0.keyframe.id.uuidString < $1.keyframe.id.uuidString}) {
            try Task.checkCancellation()
            let photo = frame.keyframe,depth = photo.depth
            try photo.validate()
            guard let evidence = photo.frameEvidence,evidence.tracking == .normal,let captureID = evidence.captureID,
                  photo.calibration != nil,frame.surfaceMask.count == depth.depthMetres.count,
                  let confidence = depth.confidence,frame.weight.isFinite,(0.0001...1).contains(frame.weight),
                  (4...1000).contains(frame.matches.count),
                  frameKeys.insert(captureID.uuidString+"/"+String(depth.timestamp)).inserted else { throw Failure.unqualifiedFrame }
            // Reuse the all-correspondence proper-rigid solver. Neither journal
            // identity nor native tracking alone supplies this registration.
            let registration = try EnvelopeRegistration.solve(frame.matches,tolerance:0.03)
            residuals[photo.id] = registration.maximumResidual
            let eligible = depth.depthMetres.indices.filter { index in
                frame.surfaceMask[index] && (minimumConfidence...2).contains(confidence[index]) && depth.depthMetres[index] != nil
            }
            guard eligible.count >= 16 else { throw Failure.insufficientSamples }
            let count = min(samplesPerFrame,eligible.count),m = depth.cameraTransform,k = depth.intrinsics
            let start = points.count
            for i in 0..<count {
                // Equal spatial-index quantiles, bounded per frame. Never fill
                // missing depth or interpolate through an excluded obstruction.
                let index = eligible[min(eligible.count-1,(2*i+1)*eligible.count/(2*count))]
                guard let value = depth.depthMetres[index],let camera = TechnicalDepthProjection.cameraPoint(
                    pixelX:(Double(index%depth.width)+0.5)*Double(depth.imageWidth)/Double(depth.width),
                    pixelY:(Double(index/depth.width)+0.5)*Double(depth.imageHeight)/Double(depth.height),
                    depthMetres:Double(value),fx:k[0],fy:k[4],cx:k[6],cy:k[7]) else { throw Failure.invalidInput }
                let world = TechnicalPoint3(x:m[0]*camera.x+m[4]*camera.y+m[8]*camera.z+m[12],
                    y:m[1]*camera.x+m[5]*camera.y+m[9]*camera.z+m[13],
                    z:m[2]*camera.x+m[6]*camera.y+m[10]*camera.z+m[14])
                points.append(registration.apply(world));weights.append(frame.weight)
            }
            frameRanges.append(start..<points.count)
            counts[photo.id] = count
        }
        let tolerance = 0.03
        guard let plane = ObservedPlaneFit.fit(points,weights:weights,tolerance:tolerance) else { throw Failure.unsupportedPlane }
        // Global robust support can hide a whole contradictory viewpoint in an
        // otherwise agreeing batch. Apply the same 80% support gate per frame;
        // weights must not erase a registered frame's architectural conflict.
        for range in frameRanges {
            let supported = range.filter { abs(plane.signedDistance(points[$0])) <= tolerance }.count
            guard Double(supported)/Double(range.count) >= 0.8 else { throw Failure.unsupportedPlane }
        }
        try Task.checkCancellation()
        return .init(referenceID:frames[0].referenceID,plane:plane,sampleCount:points.count,samplesPerFrame:counts,registrationResiduals:residuals)
    }
}
