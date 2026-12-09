import XCTest
import CoreGraphics
@testable import RoomScanner
final class ProjectDrawingSetTests:XCTestCase {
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
