import XCTest
import SceneKit
import ImageIO
@testable import RoomScanner

final class StudioScanPaletteTests: XCTestCase {
    private let blue = TechnicalPoint3(x:0.21,y:0.40,z:0.52)
    private let tan = TechnicalPoint3(x:0.66,y:0.49,z:0.33)

    func testCameraColoursRespectUserEditsAndLeaveMeasuredGeometryUntouched() throws {
        let scan = SyntheticRooms.rectangularRoom().scan
        let house = House(room:FloorPlanBuilder().build(from:scan,name:"Studio"))
        var document = SceneEditDocument.seed(house:house,source:.room,id:scan.id,scans:[scan])
        let before = document
        let id = try XCTUnwrap(document.objects.first?.sourceID)
        var palette = StudioScanPalette()
        palette.addFrame([.floor:Array(repeating:tan,count:10),.wall:Array(repeating:blue,count:9)+[tan],
                          .object(id):Array(repeating:blue,count:5)])
        palette.apply(to:&document)
        XCTAssertEqual(document.wallColor,blue)
        XCTAssertEqual(document.floorColor,tan)
        XCTAssertEqual(document.objects[0].capturedColor,blue)
        XCTAssertEqual(document.objects[0].colorSource,.cameraSample)
        XCTAssertEqual(document.objects[0].position,before.objects[0].position)
        XCTAssertEqual(document.objects[0].size,before.objects[0].size)
        XCTAssertEqual(document.shell,before.shell)
        document.objects[0].colorSource = .user
        document.objects[0].color = tan
        palette.apply(to:&document)
        XCTAssertEqual(document.objects[0].color,tan)
        try document.validate()
    }

    func testCalibratedPhotoUsesSensorPoseAndRejectsLegacyPhotos() throws {
        var scan = SyntheticRooms.rectangularRoom().scan
        scan.surfaces.removeAll { $0.category != .wall }
        scan.objects = []
        let context = try XCTUnwrap(CGContext(data:nil,width:320,height:240,bitsPerComponent:8,bytesPerRow:1280,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red:0.21,green:0.40,blue:0.52,alpha:1)
        context.fill(CGRect(x:0,y:0,width:320,height:240))
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data,"public.jpeg" as CFString,1,nil))
        CGImageDestinationAddImage(dest,try XCTUnwrap(context.makeImage()),nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        let calibration = try SurveyPhotoCalibration(sourceWidth:320,sourceHeight:240,encodedWidth:320,encodedHeight:240,
            sourceIntrinsics:[260,0,0,0,260,0,160,120,1],exifOrientation:6)
        let pose: [Double] = [1,0,0,0,0,1,0,0,0,0,1,0,0,1.2,0,1]
        var photo = SurveyPhoto(id:UUID(),roomID:scan.id,number:1,pose:pose,timestamp:10,calibration:calibration,
            frameEvidence:.init(captureID:scan.id,timestamp:10,tracking:.normal,purpose:.surveyPhoto))
        func colors() -> StudioScanPalette {
            StudioScanPalette.fromPhotos([.init(photo:photo,jpegData:data as Data)],scans:[scan])
        }
        let rgb = try XCTUnwrap(colors().color(.wall))
        XCTAssertEqual(rgb.z,blue.z,accuracy:0.04)
        XCTAssertEqual(rgb.x,blue.x,accuracy:0.04)
        photo.calibration = nil
        XCTAssertTrue(colors().isEmpty)
    }

    @MainActor func testUpholsteryFitsScanAndHonoursFinish() throws {
        for family in [SceneFurniture.chair,.sofa,.bed] {
            var object = SceneEditObject(origin:"Synthetic",name:family.title,family:family,
                position:.init(x:0,y:0,z:0),size:family.defaultSize,color:blue,colorSource:.cameraSample)
            object.size.z *= 0.65
            let root = StudioSceneBuilder.model(object)
            let half = SIMD3(Float(object.size.x),Float(object.size.y),Float(object.size.z)) * 0.5
            for node in root.childNodes {
                let (low,high) = node.boundingBox
                for corner in [low,high] {
                    let point = node.simdPosition + SIMD3(Float(corner.x),Float(corner.y),Float(corner.z))
                    for axis in 0..<3 {
                        XCTAssertLessThanOrEqual(abs(point[axis]),half[axis]+0.0001, family.title)
                    }
                }
            }
            let cloth = try XCTUnwrap(root.childNodes.first { $0.geometry.map { type(of:$0) == SCNGeometry.self } == true }?.geometry)
            XCTAssertTrue(CFGetTypeID(try XCTUnwrap(cloth.firstMaterial?.multiply.contents) as CFTypeRef) == CGImage.typeID)
            XCTAssertEqual(cloth.sources(for:.normal).first?.vectorCount,cloth.sources(for:.vertex).first?.vectorCount)
            object.finish = .metal
            let changed = StudioSceneBuilder.model(object)
            let finish = try XCTUnwrap(changed.childNodes.first { $0.geometry.map { type(of:$0) == SCNGeometry.self } == true }?.geometry?.firstMaterial)
            XCTAssertFalse(CFGetTypeID(try XCTUnwrap(finish.multiply.contents) as CFTypeRef) == CGImage.typeID)
            XCTAssertEqual((finish.metalness.contents as? NSNumber)?.doubleValue,0.75)
            XCTAssertEqual(StudioSceneBuilder.model(object,technical:true).childNodes.count,1)
        }
    }

    @MainActor func testRealisticSceneMaterialsAndLighting() throws {
        let scan = SyntheticRooms.rectangularRoom().scan
        let house = House(room:FloorPlanBuilder().build(from:scan,name:"Studio"))
        var doc = SceneEditDocument.seed(house:house,source:.room,id:scan.id,scans:[scan])
        doc.objects = []
        for (family,x,z,color) in [(SceneFurniture.sofa,-0.5,-0.87,blue),(.table,-0.4,0.26,tan),(.chair,1.0,0.35,blue)] {
            let size = family.defaultSize
            doc.objects.append(.init(origin:"Synthetic",name:family.title,family:family,
                position:.init(x:x,y:size.y/2,z:z),size:size,color:color,colorSource:.cameraSample))
        }
        let scene = StudioSceneBuilder.scene(doc,story:0,cutaway:true)
        XCTAssertEqual(scene.rootNode.childNodes.filter { $0.light?.type == .directional }.count,2)
        let sofa = try XCTUnwrap(scene.rootNode.childNodes.first { $0.name == "object:"+doc.objects[0].id.uuidString })
        XCTAssertGreaterThan(sofa.childNodes.count,12)
        #if os(macOS)
        if let path = ProcessInfo.processInfo.environment["DWALK_STUDIO_CHECK_IMAGE"] {
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.position = SCNVector3(4.2,4.5,5.2)
            camera.look(at:SCNVector3(0,0.7,0))
            camera.camera?.fieldOfView = 40
            scene.rootNode.addChildNode(camera)
            let renderer = SCNRenderer(device:nil,options:nil)
            renderer.scene = scene
            renderer.pointOfView = camera
            let image = renderer.snapshot(atTime:0,with:CGSize(width:900,height:690),antialiasingMode:.multisampling4X)
            let rep = NSBitmapImageRep(data:try XCTUnwrap(image.tiffRepresentation))
            try XCTUnwrap(rep?.representation(using:.png,properties:[:])).write(to:URL(fileURLWithPath:path))
        }
        #endif
    }
}
