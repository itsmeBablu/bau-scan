import XCTest
import CoreGraphics
import ImageIO
import PDFKit
@testable import RoomScanner
final class ProjectDrawingSetTests:XCTestCase {
    func testSheetPNGRetainsPaperDensityAnnotationsAndClippingRules() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let center = room.transform.apply(room.floorBounds.center)
        func roofPoint(_ x:Double,_ y:Double) -> TechnicalPoint3 { .init(x:x,y:2+0.2*y,z:-y) }
        let b = room.floorBounds
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[roofPoint(b.minX,b.minY),roofPoint(b.maxX,b.minY),roofPoint(b.maxX,b.maxY),roofPoint(b.minX,b.maxY)],inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:[roofPoint(center.x-0.3,center.y-0.3),roofPoint(center.x+0.3,center.y-0.3),roofPoint(center.x+0.3,center.y+0.3),roofPoint(center.x-0.3,center.y+0.3)],confirmed:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[],envelope:.init(faces:[host]),inclinedOpenings:[window])
        var revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let original = revision,preset = ProjectSheetPreset(),locale = Locale(identifier:"en")
        let png = try ProjectDrawingSet.png(revision,floorID:floor.id,projectName:"House",preset:preset,locale:locale,unit:.meters,pixelScale:1)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData,nil))
        let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any])
        XCTAssertEqual((properties[kCGImagePropertyPixelWidth as String] as? NSNumber)?.intValue,842)
        XCTAssertEqual((properties[kCGImagePropertyPixelHeight as String] as? NSNumber)?.intValue,595)
        XCTAssertEqual(try XCTUnwrap(properties[kCGImagePropertyDPIWidth as String] as? NSNumber).doubleValue,72,accuracy:0.1)
        var clipped = preset;clipped.scaleDenominator = 1
        XCTAssertThrowsError(try ProjectDrawingSet.png(revision,floorID:floor.id,projectName:"House",preset:clipped,locale:locale,unit:.meters,pixelScale:1))
        revision.floors[0].inclinedOpenings?[0].confirmed = false
        let unconfirmed = try ProjectDrawingSet.png(revision,floorID:floor.id,projectName:"House",preset:preset,locale:locale,unit:.meters,pixelScale:1)
        XCTAssertNotEqual(png,unconfirmed)
        XCTAssertEqual(original.floors[0],floor)
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try png.write(to:folder.appendingPathComponent("annotated-project-sheet.png"))
        }
    }
    func testLargeRasterPresetsHaveABoundedPixelAllocation() throws {
        let pixels = try ProjectDrawingSet.rasterSize(pageSize:CGSize(width:5000,height:5000),pixelScale:4)
        XCTAssertLessThanOrEqual(pixels.width*pixels.height,16_777_216)
        XCTAssertLessThanOrEqual(max(pixels.width,pixels.height),8192)
        XCTAssertThrowsError(try ProjectDrawingSet.rasterSize(pageSize:CGSize(width:CGFloat.infinity,height:400),pixelScale:4))
        XCTAssertThrowsError(try ProjectDrawingSet.rasterSize(pageSize:CGSize(width:842,height:595),pixelScale:0))
    }
    func testOneVectorPagePerNamedFloor() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let floors = [3,0,-1].map { i in ProjectLayoutRevision.Floor(id:UUID(),name:"Floor \(i)",order:i,elevation:Double(i)*3,house:House(room:room),sources:[]) }
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:floors,unresolved:[])
        let data = try ProjectDrawingSet.pdf(revision,projectName:"Haus Müller",locale:Locale(identifier:"de_DE"),unit:.meters)
        let provider = try XCTUnwrap(CGDataProvider(data:data as CFData))
        let document = try XCTUnwrap(CGPDFDocument(provider))
        XCTAssertEqual(document.numberOfPages,3)
        XCTAssertEqual(document.page(at:1)?.getBoxRect(.mediaBox).width,842)
        var tooLarge = ProjectSheetPreset();tooLarge.scaleDenominator = 1
        XCTAssertTrue(tooLarge.clips(House(room:room)))
        XCTAssertThrowsError(try ProjectDrawingSet.pdf(revision,projectName:"House",preset:tooLarge,locale:.current,unit:.meters))
        var fitting = ProjectSheetPreset();fitting.scaleDenominator = 100
        XCTAssertFalse(fitting.clips(House(room:room)))
        var invalid = ProjectSheetPreset();invalid.widthPoints = .infinity
        XCTAssertThrowsError(try ProjectDrawingSet.pdf(revision,projectName:"House",preset:invalid,locale:.current,unit:.meters))
    }
}

extension ProjectDrawingSetTests {
    func testScaleBarPhysicalLengthAndImperialUnits() throws {
        let metric = try XCTUnwrap(PlanRenderer.scaleBar(denominator:100,maximumPoints:160,unit:.meters))
        XCTAssertEqual(metric.displayLength,5)
        XCTAssertEqual(metric.points,5*PlanRenderer.pointsPerMeter/100,accuracy:1e-8)
        let imperial = try XCTUnwrap(PlanRenderer.scaleBar(denominator:50,maximumPoints:160,unit:.feetAndInches))
        XCTAssertEqual(imperial.suffix,"ft")
        XCTAssertEqual(imperial.metres,imperial.displayLength*0.3048,accuracy:1e-8)
        XCTAssertLessThanOrEqual(imperial.points,160)
        XCTAssertNil(PlanRenderer.scaleBar(denominator:.nan,maximumPoints:160,unit:.meters))
    }
    func testAutomaticScaleRejectsFloorTooLargeForLargestStandardScale() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Large")
        room.transform.translation = .init(x:10_000,y:10_000)
        var second = room;second.id = UUID();second.transform.translation = .init(x:-10_000,y:-10_000)
        let house = House(name:"Large",stories:[.init(index:0,rooms:[room,second])])
        XCTAssertNil(ProjectSheetPreset().resolvedScale(house))
        XCTAssertTrue(ProjectSheetPreset().clips(house))
    }
    func testPreviewRendersActualPDFAndRejectsClippedSheet() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Bedroom")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Dachgeschoss",order:1,elevation:3,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let locale = Locale(identifier:"de_DE")
        let png = try ProjectDrawingSet.previewPNG(revision,floorID:floor.id,projectName:"Haus Müller",preset:.init(),locale:locale,unit:.meters)
        XCTAssertEqual(Array(png.prefix(8)),[137,80,78,71,13,10,26,10])
        var clipped = ProjectSheetPreset();clipped.scaleDenominator = 1
        XCTAssertThrowsError(try ProjectDrawingSet.previewPNG(revision,floorID:floor.id,projectName:"House",preset:clipped,locale:locale,unit:.meters))
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let root = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
            try png.write(to:root.appendingPathComponent("drawing-preview.png"))
            try ProjectDrawingSet.pdf(revision,projectName:"Haus Müller",locale:locale,unit:.meters).write(to:root.appendingPathComponent("drawing-sheet.pdf"))
        }
    }
}

extension ProjectDrawingSetTests {
    func testCrowdedRoomNamesUseAKeyWithoutDroppingTextOrChangingGeometry() throws {
        let name = "Small utility room with a deliberately long complete room name"
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom(origin:.zero,width:1,depth:1),name:name)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[]),original = revision
        var preset = ProjectSheetPreset();preset.scaleDenominator = 100
        let locale = Locale(identifier:"en")
        let data = try ProjectDrawingSet.pdf(revision,projectName:"Example",preset:preset,locale:locale,unit:.meters)
        let document = try XCTUnwrap(PDFDocument(data:data))
        XCTAssertEqual(document.pageCount,2)
        let planText = try XCTUnwrap(document.page(at:0)?.string)
        let keyText = try XCTUnwrap(document.page(at:1)?.string)
        XCTAssertTrue(planText.contains("R1"));XCTAssertFalse(planText.contains(name))
        XCTAssertTrue(keyText.contains("Room label key"));XCTAssertTrue(keyText.contains(name))
        XCTAssertTrue(keyText.contains("R1"));XCTAssertEqual(revision,original)
        let png = try ProjectDrawingSet.png(revision,floorID:floor.id,projectName:"Example",preset:preset,locale:locale,unit:.meters,pixelScale:1)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData,nil))
        let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any])
        XCTAssertEqual((properties[kCGImagePropertyPixelHeight as String] as? NSNumber)?.intValue,1190)
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try data.write(to:folder.appendingPathComponent("small-room-key.pdf"))
            try png.write(to:folder.appendingPathComponent("small-room-key.png"))
        }
    }
}
