import XCTest
@testable import RoomScanner

final class SurveyPhotoTests: XCTestCase {
    private let identity: [Double] = [1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]
    private func photo(room: UUID? = nil) -> SurveyPhoto {
        .init(id:UUID(),roomID:room,number:99,pose:identity,timestamp:2,capturedAt:Date(timeIntervalSince1970:100))
    }
    func testNumberingRestartsInEachRoomEvenWhenRevisited() {
        let a = UUID(),b = UUID()
        let photos = SurveyPhoto.numbered([photo(room:a),photo(room:b),photo(room:a),photo(room:b),photo(room:a)])
        XCTAssertEqual(photos.map(\.number),[1,1,2,2,3])
        XCTAssertEqual(photos.map(\.roomID),[a,b,a,b,a])
    }
    func testPhotoRoundTripRetainsPosePathAndPendingStatus() throws {
        let original = photo(room:UUID())
        let data = try RoomPackage.encoder.encode(original)
        let decoded = try RoomPackage.decoder.decode(SurveyPhoto.self,from:data)
        XCTAssertEqual(original,decoded)
        XCTAssertTrue(decoded.deviceValidationPending)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        XCTAssertEqual(json["jpegPath"] as? String,original.jpegPath)
    }
    func testTransformsTranslatePositionAndRotateAllCameraAxes() throws {
        var pose = identity
        pose[12] = 2; pose[13] = 3; pose[14] = 5
        let t = TechnicalTransform(translation:.init(x:10,y:-1,z:4),xAxis:.init(x:0,y:0,z:-1),
                                   yAxis:.init(x:0,y:1,z:0),zAxis:.init(x:1,y:0,z:0))
        let transformed = SurveyPhoto.transformedPose(pose,by:t)
        XCTAssertEqual(Array(transformed[12...14]),[15,2,2])
        XCTAssertEqual(Array(transformed[0...2]),[0,0,-1])
        XCTAssertEqual(Array(transformed[8...10]),[1,0,0])
        var record = photo()
        record.displayPose = transformed
        XCTAssertNoThrow(try record.validate())
    }
    func testSettingsGatesCameraButtonAndPerformanceCaps() {
        XCTAssertTrue(ScanPhotoPolicy.buttonVisible(enabled:true,cameraRunning:true))
        XCTAssertFalse(ScanPhotoPolicy.buttonVisible(enabled:false,cameraRunning:true))
        XCTAssertFalse(ScanPhotoPolicy.buttonVisible(enabled:true,cameraRunning:false))
        XCTAssertFalse(ScanPhotoPolicy.buttonVisible(enabled:false,cameraRunning:false))
        XCTAssertLessThan(ScanPerformance.performance.previewVertices,ScanPerformance.balanced.previewVertices)
        XCTAssertLessThan(ScanPerformance.balanced.previewTriangles,ScanPerformance.quality.previewTriangles)
    }
    func testOptionalPhotoSidecarLegacyReadRoundTripAndUnsafePath() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        XCTAssertNil(try SurveyPhotoStore.read(from:root).photos)
        let record = photo()
        let bytes = Data([0xff,0xd8,0xff,0xd9])
        try SurveyPhotoStore.write([record],assets:[record.id:bytes],to:root)
        let read = try SurveyPhotoStore.read(from:root)
        XCTAssertEqual(read.photos,[record])
        XCTAssertEqual(read.assets[record.id],bytes)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with:RoomPackage.encoder.encode(record)) as? [String:Any])
        json["jpegPath"] = "../private.jpg"
        XCTAssertThrowsError(try RoomPackage.decoder.decode(SurveyPhoto.self,from:JSONSerialization.data(withJSONObject:json)))
    }
    func testRejectsInvalidCameraFrame() {
        var record = photo()
        record.pose[0] = -1
        XCTAssertThrowsError(try record.validate())
        record = photo()
        record.pose[12] = .nan
        XCTAssertThrowsError(try record.validate())
    }
    private func calibration(orientation:Int = 1) throws -> SurveyPhotoCalibration {
        try .init(sourceWidth:4000,sourceHeight:3000,encodedWidth:1600,encodedHeight:1199,
            sourceIntrinsics:[2000,0,0,0,2100,0,1900,1400,1],exifOrientation:orientation)
    }
    func testFrameEvidenceRoundTripLegacyAndInvalidTimestamp() throws {
        var current = photo()
        XCTAssertNil(try RoomPackage.decoder.decode(SurveyPhoto.self,from:RoomPackage.encoder.encode(current)).frameEvidence)
        current.frameEvidence = .init(captureID:UUID(),timestamp:current.timestamp,tracking:.normal,purpose:.surveyPhoto,
            exposureDuration:1.0/60,exposureOffset:-0.5,ambientIntensity:200)
        let decoded = try RoomPackage.decoder.decode(SurveyPhoto.self,from:RoomPackage.encoder.encode(current))
        XCTAssertEqual(decoded,current)
        for value in [Double.nan,3] {
            var invalid = current;invalid.frameEvidence?.timestamp = value
            XCTAssertThrowsError(try invalid.validate())
        }
        var invalid = current;invalid.frameEvidence?.version = 2
        XCTAssertThrowsError(try RoomPackage.decoder.decode(SurveyPhoto.self,from:RoomPackage.encoder.encode(invalid)))
        invalid = current;invalid.frameEvidence?.exposureDuration = 0
        XCTAssertThrowsError(try invalid.validate())
        invalid = current;invalid.frameEvidence?.ambientIntensity = -1
        XCTAssertThrowsError(try invalid.validate())
        invalid = current;invalid.frameEvidence?.exposureOffset = .infinity
        XCTAssertThrowsError(try invalid.validate())
    }
    func testCalibrationRetainsSensorCoordinatesAndIndependentResizeAxes() throws {
        let c = try calibration()
        XCTAssertEqual(c.encodedIntrinsics[0],800,accuracy:1e-10)
        XCTAssertEqual(c.encodedIntrinsics[4],839.3,accuracy:1e-10)
        let pixel = try XCTUnwrap(c.sensorPixel(cameraPoint:.init(x:1,y:0.5,z:-2)))
        XCTAssertEqual(pixel.x,1160,accuracy:1e-10)
        XCTAssertEqual(pixel.y,1400*1199.0/3000-839.3/4,accuracy:1e-10)
        XCTAssertNil(c.sensorPixel(cameraPoint:.init(x:0,y:0,z:1)))
        XCTAssertNil(c.sensorPixel(cameraPoint:.init(x:.nan,y:0,z:-1)))
    }
    func testAllExifOrientationsMapOffCentrePixelsWithoutChangingIntrinsics() throws {
        let expected:[Point2D] = [.init(x:100,y:200),.init(x:1500,y:200),.init(x:1500,y:999),.init(x:100,y:999),
            .init(x:200,y:100),.init(x:999,y:100),.init(x:999,y:1500),.init(x:200,y:1500)]
        let original = try calibration()
        for orientation in 1...8 {
            let c = try calibration(orientation:orientation)
            XCTAssertEqual(c.displayedPixel(.init(x:100,y:200)),expected[orientation-1])
            XCTAssertEqual(c.encodedIntrinsics,original.encodedIntrinsics)
            XCTAssertEqual(c.displayWidth,orientation >= 5 ? 1199 : 1600)
            XCTAssertEqual(c.displayHeight,orientation >= 5 ? 1600 : 1199)
        }
    }
    func testCalibrationRoundTripAndLegacyAbsencePreserveEvidence() throws {
        let legacy = photo(),legacyBytes = try RoomPackage.encoder.encode(legacy)
        XCTAssertNil(try RoomPackage.decoder.decode(SurveyPhoto.self,from:legacyBytes).calibration)
        XCTAssertNil((try JSONSerialization.jsonObject(with:legacyBytes) as? [String:Any])?["calibration"])
        var current = legacy;current.calibration = try calibration(orientation:6)
        current.displayPose = SurveyPhoto.transformedPose(current.pose,by:.init(translation:.init(x:10,y:2,z:3),
            xAxis:.init(x:1,y:0,z:0),yAxis:.init(x:0,y:1,z:0),zAxis:.init(x:0,y:0,z:1)))
        let decoded = try RoomPackage.decoder.decode(SurveyPhoto.self,from:RoomPackage.encoder.encode(current))
        XCTAssertEqual(decoded,current);XCTAssertEqual(decoded.pose,legacy.pose)
        XCTAssertEqual(decoded.calibration?.sourceIntrinsics,current.calibration?.sourceIntrinsics)
    }
    func testMalformedAndFutureCalibrationIsNotSilentlyTreatedAsLegacy() throws {
        var current = photo();current.calibration = try calibration()
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with:RoomPackage.encoder.encode(current)) as? [String:Any])
        let invalid:[(String,Any)] = [("version",2),("sourceWidth",0),("encodedHeight",40000),("exifOrientation",9),
            ("sourceIntrinsics",[0,0,0,0,2100,0,1900,1400,1]),("sourceIntrinsics",[2000,1,0,0,2100,0,1900,1400,1])]
        for (key,value) in invalid {
            var json = original,c = try XCTUnwrap(json["calibration"] as? [String:Any]);c[key] = value;json["calibration"] = c
            XCTAssertThrowsError(try RoomPackage.decoder.decode(SurveyPhoto.self,from:JSONSerialization.data(withJSONObject:json)))
        }
    }
}
