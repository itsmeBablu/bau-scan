import Foundation
import ImageIO
import CoreImage

/// Shared bounded image decoding/encoding, with no UI or AR dependency. Call
/// from the thumbnail actor or an explicitly owned background worker.
enum PhotoImageProcessor {
    private static let context = CIContext(options:[.cacheIntermediates:false])
    /// AR camera axes are sensor axes. World-up projected onto the sensor
    /// supplies roll without tying the saved photo to the current screen.
    static func sensorOrientation(cameraPose:[Double]?) -> CGImagePropertyOrientation {
        guard let pose = cameraPose,pose.count == 16,pose.allSatisfy(\.isFinite) else { return .up }
        let x = pose[1],y = pose[5]
        guard hypot(x,y) >= 0.5 else { return .up } // Looking almost straight up/down: no reliable roll.
        if abs(x) > abs(y) { return x < 0 ? .right : .left }
        return y >= 0 ? .up : .down
    }

    static func thumbnail(_ data:Data,maximumPixelSize:Int,cameraPose:[Double]? = nil) throws -> CGImage {
        try Task.checkCancellation()
        guard (1...2400).contains(maximumPixelSize),!data.isEmpty,data.count <= 20*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
        guard let source = CGImageSourceCreateWithData(data as CFData,[kCGImageSourceShouldCache:false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:maximumPixelSize] as CFDictionary)
        else { throw CocoaError(.fileReadCorruptFile) }
        try Task.checkCancellation()
        let properties = CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any]
        let tagged = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
        let orientation = sensorOrientation(cameraPose:cameraPose)
        // ImageIO already applies explicit non-up EXIF. Only legacy native AR
        // sensor photos use the pose fallback; arbitrary attachments pass nil.
        if tagged == 1,orientation != .up {
            let upright = CIImage(cgImage:image).oriented(orientation)
            guard let rotated = context.createCGImage(upright,from:upright.extent) else { throw CocoaError(.fileReadCorruptFile) }
            return rotated
        }
        return image
    }

    /// Normalizes orientation and writes a fresh JPEG without copying GPS/EXIF.
    /// Source bytes and the selected original file remain unchanged.
    static func jpeg(_ data:Data,maximumPixelSize:Int = 1600,quality:Double = 0.8) throws -> Data {
        guard quality.isFinite,(0...1).contains(quality) else { throw CocoaError(.coderInvalidValue) }
        let image = try thumbnail(data,maximumPixelSize:maximumPixelSize),output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output,"public.jpeg" as CFString,1,nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(destination,image,[kCGImageDestinationLossyCompressionQuality:quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        try Task.checkCancellation()
        guard output.length <= 4*1_048_576 else { throw CocoaError(.fileWriteOutOfSpace) }
        return output as Data
    }
}
