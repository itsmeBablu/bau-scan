#if os(iOS)
import ARKit
import CoreImage
import UIKit
import ImageIO

enum TechnicalRoomKeyframeCollector {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    /// Called on a worker; AR buffers are retained only for this bounded image encoding.
    static func capture(frame: ARFrame, depth: TechnicalDepthSnapshot, maximumDimension: CGFloat = 1280,orientForDisplay:Bool = false) -> TechnicalCaptureKeyframe? {
        guard let encoded = jpeg(frame:frame,maximumDimension:maximumDimension,orientForDisplay:orientForDisplay) else { return nil }
        return .init(id: UUID(),jpegData:encoded.data,jpegWidth:encoded.width,jpegHeight:encoded.height,depth:depth,capturedAt:Date())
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
