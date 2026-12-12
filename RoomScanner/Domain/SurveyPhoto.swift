import Foundation

/// Camera pose is column-major, Y-up, metres. A photo is evidence, not a measurement.
struct SurveyPhoto: Codable, Equatable, Identifiable {
    var id: UUID
    var roomID: UUID?
    var number: Int
    var pose: [Double]
    var displayPose: [Double]?
    var timestamp: Double
    var capturedAt: Date?
    var deviceValidationPending = true
    /// Nil for legacy evidence. Intrinsics describe sensor pixels, not displayPose.
    var calibration: SurveyPhotoCalibration?
    var frameEvidence: CaptureFrameEvidence?
    var jpegPath: String { "survey-photos/\(id.uuidString).jpg" }
    var viewingPose: [Double] { displayPose ?? pose }
    enum CodingKeys: String,CodingKey { case id,roomID,number,pose,displayPose,timestamp,capturedAt,deviceValidationPending,jpegPath,calibration,frameEvidence }
    init(id: UUID,roomID: UUID? = nil,number: Int,pose: [Double],displayPose: [Double]? = nil,timestamp: Double,capturedAt: Date? = nil,calibration:SurveyPhotoCalibration? = nil,frameEvidence:CaptureFrameEvidence? = nil) {
        self.id = id; self.roomID = roomID; self.number = number; self.pose = pose
        self.displayPose = displayPose; self.timestamp = timestamp; self.capturedAt = capturedAt
        self.calibration = calibration
        self.frameEvidence = frameEvidence
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        id = try c.decode(UUID.self,forKey:.id)
        roomID = try c.decodeIfPresent(UUID.self,forKey:.roomID)
        number = try c.decode(Int.self,forKey:.number)
        pose = try c.decode([Double].self,forKey:.pose)
        displayPose = try c.decodeIfPresent([Double].self,forKey:.displayPose)
        timestamp = try c.decode(Double.self,forKey:.timestamp)
        capturedAt = try c.decodeIfPresent(Date.self,forKey:.capturedAt)
        deviceValidationPending = try c.decodeIfPresent(Bool.self,forKey:.deviceValidationPending) ?? true
        calibration = try c.decodeIfPresent(SurveyPhotoCalibration.self,forKey:.calibration)
        frameEvidence = try c.decodeIfPresent(CaptureFrameEvidence.self,forKey:.frameEvidence)
        if let path = try c.decodeIfPresent(String.self,forKey:.jpegPath),path != jpegPath { throw CocoaError(.fileReadCorruptFile) }
        try validate()
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy:CodingKeys.self)
        try c.encode(id,forKey:.id); try c.encodeIfPresent(roomID,forKey:.roomID)
        try c.encode(number,forKey:.number); try c.encode(pose,forKey:.pose)
        try c.encodeIfPresent(displayPose,forKey:.displayPose); try c.encode(timestamp,forKey:.timestamp)
        try c.encodeIfPresent(capturedAt,forKey:.capturedAt); try c.encode(deviceValidationPending,forKey:.deviceValidationPending)
        try c.encode(jpegPath,forKey:.jpegPath)
        try c.encodeIfPresent(calibration,forKey:.calibration)
        try c.encodeIfPresent(frameEvidence,forKey:.frameEvidence)
    }

    func validate() throws {
        try calibration?.validate()
        try frameEvidence?.validate(timestamp:timestamp)
        func rigid(_ m: [Double]) -> Bool {
            guard m.count == 16,m.allSatisfy(\.isFinite),abs(m[3])+abs(m[7])+abs(m[11])+abs(m[15]-1) < 0.001 else { return false }
            let x = TechnicalPoint3(x:m[0],y:m[1],z:m[2]),y = TechnicalPoint3(x:m[4],y:m[5],z:m[6]),z = TechnicalPoint3(x:m[8],y:m[9],z:m[10])
            return abs(MEPVector.dot(x,x)-1) < 0.001 && abs(MEPVector.dot(y,y)-1) < 0.001 &&
                abs(MEPVector.dot(z,z)-1) < 0.001 && MEPVector.dot(MEPVector.cross(x,y),z) > 0.999
        }
        guard number > 0, timestamp.isFinite,rigid(pose),displayPose.map(rigid) ?? true,
              capturedAt.map({ $0.timeIntervalSince1970.isFinite }) ?? true else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
    /// Each room has an independent sequence; acquisition order stays unchanged.
    static func numbered(_ photos: [Self]) -> [Self] {
        var counts: [UUID?: Int] = [:]
        return photos.map { original in
            var photo = original
            counts[photo.roomID,default:0] += 1
            photo.number = counts[photo.roomID]!
            return photo
        }
    }
    static func transformedPose(_ pose: [Double], by transform: TechnicalTransform) -> [Double] {
        guard pose.count == 16 else { return pose }
        var result = pose
        let zero = TechnicalReferenceFrame.apply(transform,to:.init(x:0,y:0,z:0))
        for col in 0..<4 {
            let point = TechnicalReferenceFrame.apply(transform,to:.init(x:pose[col*4],y:pose[col*4+1],z:pose[col*4+2]))
            result[col*4] = point.x - (col == 3 ? 0 : zero.x)
            result[col*4+1] = point.y - (col == 3 ? 0 : zero.y)
            result[col*4+2] = point.z - (col == 3 ? 0 : zero.z)
        }
        return result
    }
}

/// Native acquisition facts, independent of geometry/photographic quality scores.
/// A capture ID groups journal records; it never proves coordinate registration.
struct CaptureFrameEvidence: Codable, Equatable {
    enum Purpose:String,Codable { case surveyPhoto,reconstruction }
    enum Tracking:String,Codable { case normal,initializing,excessiveMotion,insufficientFeatures,relocalizing,unavailable,unknown }
    var version = 1
    var captureID:UUID?
    var timestamp:Double
    var tracking:Tracking
    var purpose:Purpose
    var exposureDuration:Double?
    var exposureOffset:Double?
    var ambientIntensity:Double?
    func validate(timestamp expected:Double) throws {
        guard version == 1,timestamp.isFinite,timestamp >= 0,timestamp == expected,
              exposureDuration.map({$0.isFinite && $0 > 0}) ?? true,
              exposureOffset.map(\.isFinite) ?? true,
              ambientIntensity.map({$0.isFinite && $0 >= 0}) ?? true else { throw CocoaError(.fileReadCorruptFile) }
    }
}

/// Versioned optical calibration of an encoded survey JPEG. Coordinates are
/// continuous image coordinates (pixel centres at n+0.5). EXIF only affects display.
/// Camera coordinates use ARKit's right-handed X-right/Y-up/-Z-forward frame.
struct SurveyPhotoCalibration: Codable, Equatable {
    let version: Int
    let sourceWidth: Int
    let sourceHeight: Int
    let encodedWidth: Int
    let encodedHeight: Int
    /// Original column-major 3x3 matrix at source resolution.
    let sourceIntrinsics: [Double]
    let exifOrientation: Int

    init(sourceWidth:Int,sourceHeight:Int,encodedWidth:Int,encodedHeight:Int,
         sourceIntrinsics:[Double],exifOrientation:Int) throws {
        version = 1;self.sourceWidth = sourceWidth;self.sourceHeight = sourceHeight
        self.encodedWidth = encodedWidth;self.encodedHeight = encodedHeight
        self.sourceIntrinsics = sourceIntrinsics;self.exifOrientation = exifOrientation
        try validate()
    }
    func validate() throws {
        guard version == 1,[sourceWidth,sourceHeight,encodedWidth,encodedHeight].allSatisfy({(1...32768).contains($0)}),
              (1...8).contains(exifOrientation),sourceIntrinsics.count == 9,
              sourceIntrinsics.allSatisfy(\.isFinite),sourceIntrinsics[0] > 0,sourceIntrinsics[4] > 0,
              [1,2,3,5].allSatisfy({abs(sourceIntrinsics[$0]) < 1e-9}),abs(sourceIntrinsics[8]-1) < 1e-9,
              (0...Double(sourceWidth)).contains(sourceIntrinsics[6]),
              (0...Double(sourceHeight)).contains(sourceIntrinsics[7]) else { throw CocoaError(.fileReadCorruptFile) }
    }
    var encodedIntrinsics:[Double] {
        guard sourceIntrinsics.count == 9,sourceWidth > 0,sourceHeight > 0 else { return [] }
        let sx = Double(encodedWidth)/Double(sourceWidth),sy = Double(encodedHeight)/Double(sourceHeight)
        return sourceIntrinsics.enumerated().map { index,value in value * (index%3 == 0 ? sx : index%3 == 1 ? sy : 1) }
    }
    /// Does not clip off-image pixels; consumers decide visibility separately.
    func sensorPixel(cameraPoint:TechnicalPoint3) -> Point2D? {
        guard (try? validate()) != nil,[cameraPoint.x,cameraPoint.y,cameraPoint.z].allSatisfy(\.isFinite),cameraPoint.z < -1e-9 else { return nil }
        let k = encodedIntrinsics,depth = -cameraPoint.z
        let p = Point2D(x:k[0]*cameraPoint.x/depth+k[6],y:k[7]-k[4]*cameraPoint.y/depth)
        return p.x.isFinite && p.y.isFinite ? p : nil
    }
    var displayWidth:Int { exifOrientation >= 5 ? encodedHeight : encodedWidth }
    var displayHeight:Int { exifOrientation >= 5 ? encodedWidth : encodedHeight }
    func displayedPixel(_ p:Point2D) -> Point2D? {
        guard (try? validate()) != nil,p.x.isFinite,p.y.isFinite else { return nil }
        let w = Double(encodedWidth),h = Double(encodedHeight)
        switch exifOrientation {
        case 1:return p
        case 2:return .init(x:w-p.x,y:p.y)
        case 3:return .init(x:w-p.x,y:h-p.y)
        case 4:return .init(x:p.x,y:h-p.y)
        case 5:return .init(x:p.y,y:p.x)
        case 6:return .init(x:h-p.y,y:p.x)
        case 7:return .init(x:h-p.y,y:w-p.x)
        case 8:return .init(x:p.y,y:w-p.x)
        default:return nil
        }
    }
}

enum ScanPhotoPolicy {
    static let preferenceKey = "capture.cameraPhotos"
    static func buttonVisible(enabled: Bool, cameraRunning: Bool) -> Bool { enabled && cameraRunning }
}

struct SurveyPhotoImage: Equatable, Identifiable {
    let photo: SurveyPhoto
    let jpegData: Data
    var roomName = ""
    var id: UUID { photo.id }
    var title: String { (roomName.isEmpty ? "" : roomName+" · ")+AppLanguage.text("Photo")+" \(photo.number)" }
}

enum ScanPerformance: String, CaseIterable {
    case quality, balanced, performance
    static let preferenceKey = "capture.performance"
    var previewInterval: Double { switch self { case .quality: 0.5; case .balanced: 1; case .performance: 2 } }
    var previewVertices: Int { switch self { case .quality: 60_000; case .balanced: 30_000; case .performance: 12_000 } }
    var previewTriangles: Int { switch self { case .quality: 40_000; case .balanced: 20_000; case .performance: 8_000 } }
}
