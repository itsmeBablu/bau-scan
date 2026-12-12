#if os(iOS)
import ARKit
import CoreImage
import UIKit
import ImageIO

enum TechnicalRoomKeyframeCollector {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    /// Called on a worker; AR buffers are retained only for this bounded image encoding.
    static func capture(frame: ARFrame, depth: TechnicalDepthSnapshot, maximumDimension: CGFloat = 1280,orientForDisplay:Bool = false,captureID:UUID? = nil,purpose:CaptureFrameEvidence.Purpose = .reconstruction) -> TechnicalCaptureKeyframe? {
        guard let encoded = jpeg(frame:frame,maximumDimension:maximumDimension,orientForDisplay:orientForDisplay) else { return nil }
        let k = frame.camera.intrinsics,m = frame.camera.transform
        let intrinsics = (0..<3).flatMap { c in (0..<3).map { Double(k[c][$0]) } }
        let pose = (0..<4).flatMap { c in (0..<4).map { Double(m[c][$0]) } }
        guard depth.timestamp == frame.timestamp,depth.cameraTransform == pose,depth.intrinsics == intrinsics,
              depth.imageWidth == CVPixelBufferGetWidth(frame.capturedImage),
              depth.imageHeight == CVPixelBufferGetHeight(frame.capturedImage),
              let calibration = try? SurveyPhotoCalibration(sourceWidth:depth.imageWidth,sourceHeight:depth.imageHeight,
                encodedWidth:encoded.width,encodedHeight:encoded.height,sourceIntrinsics:intrinsics,exifOrientation:encoded.orientation) else { return nil }
        return .init(id: UUID(),jpegData:encoded.data,jpegWidth:encoded.width,jpegHeight:encoded.height,depth:depth,capturedAt:Date(),calibration:calibration,frameEvidence:evidence(frame:frame,captureID:captureID,purpose:purpose))
    }
    static func evidence(frame:ARFrame,captureID:UUID?,purpose:CaptureFrameEvidence.Purpose) -> CaptureFrameEvidence {
        let tracking:CaptureFrameEvidence.Tracking
        switch frame.camera.trackingState {
        case .normal:tracking = .normal
        case .notAvailable:tracking = .unavailable
        case .limited(let reason):
            switch reason {
            case .initializing:tracking = .initializing
            case .excessiveMotion:tracking = .excessiveMotion
            case .insufficientFeatures:tracking = .insufficientFeatures
            case .relocalizing:tracking = .relocalizing
            @unknown default:tracking = .unknown
            }
        @unknown default:tracking = .unknown
        }
        let duration = frame.camera.exposureDuration,offset = Double(frame.camera.exposureOffset)
        let ambient = frame.lightEstimate.map { Double($0.ambientIntensity) }
        return .init(captureID:captureID,timestamp:frame.timestamp,tracking:tracking,purpose:purpose,
            exposureDuration:duration.isFinite && duration > 0 ? duration : nil,
            exposureOffset:offset.isFinite ? offset : nil,
            ambientIntensity:ambient.flatMap {$0.isFinite && $0 >= 0 ? $0 : nil})
    }
    static func jpeg(frame: ARFrame, maximumDimension: CGFloat = 1600,orientForDisplay:Bool = false) -> (data:Data,width:Int,height:Int,orientation:Int)? {
        let interval = PerformanceTrace.begin("CapturePhotoEncoding")
        defer { interval.end() }
        let source = CIImage(cvPixelBuffer: frame.capturedImage)
        let scale = min(1,maximumDimension/max(source.extent.width,source.extent.height))
        let image = source.transformed(by: CGAffineTransform(scaleX: scale,y: scale))
        guard let cg = context.createCGImage(image,from:image.extent) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output,"public.jpeg" as CFString,1,nil) else { return nil }
        let pose = (0..<4).flatMap { c in (0..<4).map { Double(frame.camera.transform[c][$0]) } }
        let orientation = orientForDisplay ? PhotoImageProcessor.sensorOrientation(cameraPose:pose) : .up
        CGImageDestinationAddImage(destination,cg,[kCGImagePropertyOrientation:orientation.rawValue,kCGImageDestinationLossyCompressionQuality:0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination),output.length <= 4*1_048_576 else { return nil }
        let jpeg = output as Data
        return (jpeg,cg.width,cg.height,Int(orientation.rawValue))
    }
}
#endif
