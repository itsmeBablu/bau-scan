#if os(iOS)
import ARKit
import Darwin

enum TechnicalRoomFrameProcessor {
    /// Validate the raycast against a small confidence-filtered depth neighborhood.
    /// The caller supplies image coordinates after ARFrame's display transform.
    static func depthAgreement(frame:ARFrame,imagePoint:CGPoint,world:SIMD4<Float>) -> TechnicalDepthAgreement.Result {
        guard let depth = frame.sceneDepth,let confidence = depth.confidenceMap,
              CVPixelBufferGetPixelFormatType(depth.depthMap) == kCVPixelFormatType_DepthFloat32,
              imagePoint.x.isFinite,imagePoint.y.isFinite,(0...1).contains(imagePoint.x),(0...1).contains(imagePoint.y) else { return .unavailable }
        let map = depth.depthMap,width = CVPixelBufferGetWidth(map),height = CVPixelBufferGetHeight(map)
        guard width > 0,height > 0,CVPixelBufferGetWidth(confidence) == width,CVPixelBufferGetHeight(confidence) == height else { return .unavailable }
        CVPixelBufferLockBaseAddress(map,.readOnly); CVPixelBufferLockBaseAddress(confidence,.readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map,.readOnly); CVPixelBufferUnlockBaseAddress(confidence,.readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map),let quality = CVPixelBufferGetBaseAddress(confidence) else { return .unavailable }
        let x = min(width-1,Int(imagePoint.x*CGFloat(width))),y = min(height-1,Int(imagePoint.y*CGFloat(height)))
        var samples:[Double] = []
        for row in max(0,y-1)...min(height-1,y+1) {
            let values = base.advanced(by:row*CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to:Float.self)
            for column in max(0,x-1)...min(width-1,x+1) where quality.load(fromByteOffset:row*CVPixelBufferGetBytesPerRow(confidence)+column,as:UInt8.self) >= 1 {
                samples.append(Double(values[column]))
            }
        }
        let cameraPoint = frame.camera.transform.inverse * world
        return TechnicalDepthAgreement.assess(expectedMetres:Double(-cameraPoint.z),samples:samples)
    }
    /// Bounded raw-depth observations for live guidance. No image is retained.
    static func coverageSamples(frame:ARFrame) -> [TechnicalMeshCoverage.Sample] {
        guard let depth = frame.sceneDepth, CVPixelBufferGetPixelFormatType(depth.depthMap) == kCVPixelFormatType_DepthFloat32 else { return [] }
        let map = depth.depthMap,confidence = depth.confidenceMap
        CVPixelBufferLockBaseAddress(map,.readOnly)
        if let confidence { CVPixelBufferLockBaseAddress(confidence,.readOnly) }
        defer { CVPixelBufferUnlockBaseAddress(map,.readOnly); if let confidence { CVPixelBufferUnlockBaseAddress(confidence,.readOnly) } }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return [] }
        let width = CVPixelBufferGetWidth(map),height = CVPixelBufferGetHeight(map)
        guard width > 0,height > 0 else { return [] }
        let k = frame.camera.intrinsics,t = frame.camera.transform
        let image = frame.camera.imageResolution
        var samples:[TechnicalMeshCoverage.Sample] = []
        samples.reserveCapacity(1024)
        for y in stride(from:0,to:height,by:max(1,height/24)) {
            let row = base.advanced(by:y*CVPixelBufferGetBytesPerRow(map)).assumingMemoryBound(to:Float.self)
            for x in stride(from:0,to:width,by:max(1,width/32)) {
                let z = row[x]
                guard z.isFinite,z > 0.15,z < 5 else { continue }
                guard let p = TechnicalDepthProjection.cameraPoint(pixelX:(Double(x)+0.5)*image.width/Double(width),pixelY:(Double(y)+0.5)*image.height/Double(height),depthMetres:Double(z),fx:Double(k[0][0]),fy:Double(k[1][1]),cx:Double(k[2][0]),cy:Double(k[2][1])) else { continue }
                let world = t * SIMD4<Float>(Float(p.x),Float(p.y),Float(p.z),1)
                var confidenceValue:UInt8?
                if let confidence,CVPixelBufferGetWidth(confidence) == width,CVPixelBufferGetHeight(confidence) == height,let bytes = CVPixelBufferGetBaseAddress(confidence) {
                    confidenceValue = bytes.load(fromByteOffset:y*CVPixelBufferGetBytesPerRow(confidence)+x,as:UInt8.self)
                }
                samples.append(.init(point:.init(x:Double(world.x),y:Double(world.y),z:Double(world.z)),confidence:confidenceValue))
            }
        }
        return samples
    }
    /// Sparse validity sampling avoids copying a depth image on every diagnostics update.
    static func depthCoverage(frame: ARFrame) -> Double? {
        guard let buffer = frame.sceneDepth?.depthMap,
              CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32 else { return nil }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        var valid = 0, total = 0
        for y in stride(from: 0, to: height, by: max(1, height / 20)) {
            let row = base.advanced(by: y * rowBytes).assumingMemoryBound(to: Float.self)
            for x in stride(from: 0, to: width, by: max(1, width / 20)) {
                total += 1
                if row[x].isFinite && row[x] > 0 { valid += 1 }
            }
        }
        return total > 0 ? Double(valid) / Double(total) : nil
    }
    /// Copies one raw scene-depth frame. No temporal smoothing is presented as raw depth.
    static func depthSnapshot(frame: ARFrame, alignmentVerified: Bool) -> TechnicalDepthSnapshot? {
        guard let depth = frame.sceneDepth else { return nil }
        let buffer = depth.depthMap
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32 else { return nil }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        guard width > 0, height > 0, width <= 1024, height <= 1024 else { return nil }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        var values: [Float?] = []
        values.reserveCapacity(width * height)
        for row in 0..<height {
            let pixels = base.advanced(by: row * stride).assumingMemoryBound(to: Float.self)
            for column in 0..<width {
                let value = pixels[column]
                values.append(value.isFinite && value > 0 ? value : nil)
            }
        }
        var confidence: [UInt8]?
        if let map = depth.confidenceMap,
           CVPixelBufferGetWidth(map) == width, CVPixelBufferGetHeight(map) == height {
            CVPixelBufferLockBaseAddress(map, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
            if let address = CVPixelBufferGetBaseAddress(map) {
                let rowStride = CVPixelBufferGetBytesPerRow(map)
                var copied: [UInt8] = []
                copied.reserveCapacity(width * height)
                for row in 0..<height {
                    let pixels = address.advanced(by: row * rowStride).assumingMemoryBound(to: UInt8.self)
                    copied.append(contentsOf: UnsafeBufferPointer(start: pixels, count: width))
                }
                confidence = copied
            }
        }
        let transform = frame.camera.transform, intrinsics = frame.camera.intrinsics
        return .init(timestamp: frame.timestamp, width: width, height: height,
            imageWidth: Int(frame.camera.imageResolution.width), imageHeight: Int(frame.camera.imageResolution.height),
            cameraTransform: (0..<4).flatMap { column in (0..<4).map { Double(transform[column][$0]) } },
            intrinsics: (0..<3).flatMap { column in (0..<3).map { Double(intrinsics[column][$0]) } },
            depthMetres: values, confidence: confidence, alignmentVerified: alignmentVerified)
    }

    static func residentMemoryBytes() -> UInt64? {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? UInt64(info.resident_size) : nil
    }
}
#endif
