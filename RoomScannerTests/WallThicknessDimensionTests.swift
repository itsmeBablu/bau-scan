import XCTest
import PDFKit
@testable import RoomScanner

final class WallThicknessDimensionTests:XCTestCase {
    private let english = Locale(identifier:"en")
    private func house() -> House {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.walls[0].thickness = 0.24;room.walls[0].thicknessProvenance = .manuallyVerified
        return House(room:room)
    }
    func testSpansMatchDrawnFacesAndLabelsHaveOnlyValuesInEveryUnit() throws {
        let house = house(),graph = HouseWallGraph(house:house)
        let items = WallThicknessDimension.items(house:house,graph:graph)
        XCTAssertEqual(items.count,1,"The other three widths are drawing defaults, not measured dimensions")
        let verified = try XCTUnwrap(items.first(where:{abs($0.thickness-0.24)<1e-8}))
        XCTAssertEqual(verified.span.length,0.24,accuracy:1e-8)
        XCTAssertEqual(verified.witnesses.count,2)
        XCTAssertTrue(verified.source == .entered)
        for item in items {
            let wall = try XCTUnwrap(graph.walls.first(where:{$0.id == item.id}))
            XCTAssertEqual(item.span.length,wall.thickness,accuracy:1e-8)
            XCTAssertEqual(item.span.direction.x*wall.segment.direction.x+item.span.direction.y*wall.segment.direction.y,0,accuracy:1e-8)
            for witness in item.witnesses {
                XCTAssertEqual(abs(witness.direction.x*wall.segment.direction.x+witness.direction.y*wall.segment.direction.y),1,accuracy:1e-8)
            }
            for unit in MeasurementUnit.allCases {
                XCTAssertEqual(WallThicknessDimension.label(item,unit:unit,locale:english),MeasurementFormat.length(wall.thickness,unit:unit,locale:english))
            }
        }
    }
    func testDefaultAndLegacyUnqualifiedWidthsNeverAppearAsMeasuredThickness() {
        var plan = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        for value in [0.1,0.24] {
            for provenance in [SharedWallMeasurement.Source?.none,.some(.assumed),.some(.unknown)] {
                for i in plan.walls.indices { plan.walls[i].thickness = value;plan.walls[i].thicknessProvenance = provenance }
                let house = House(room:plan)
                XCTAssertTrue(WallThicknessDimension.items(house:house,graph:HouseWallGraph(house:house)).isEmpty)
                XCTAssertTrue(RoomMeasurements(plan:plan).walls.allSatisfy {$0.thickness == nil})
            }
        }
        for provenance in [SharedWallMeasurement.Source.manuallyVerified,.estimatedFromBothRooms] {
            for i in plan.walls.indices { plan.walls[i].thickness = 0.1;plan.walls[i].thicknessProvenance = provenance }
            let house = House(room:plan)
            XCTAssertEqual(WallThicknessDimension.items(house:house,graph:HouseWallGraph(house:house)).count,4,"A supported value equal to the old default remains valid")
        }
    }
    func testDoorWindowCutsAreNotUsedAsWallFaceAnchorsAndSourceIsUntouched() throws {
        let house = house(),before = house,graph = HouseWallGraph(house:house)
        let solids = ResolvedWallGeometry.solids(house:house,graph:graph,planCut:true).filter {$0.bottom == 0}
        for item in WallThicknessDimension.items(house:house,graph:graph) {
            let midpoint = (item.witnesses[0].start+item.witnesses[1].start)*0.5
            XCTAssertTrue(solids.contains {$0.wallID == item.id && Polygon2D.contains($0.footprint,midpoint)})
        }
        XCTAssertEqual(house,before)
    }
    func testPDFSVGDXFRenderNumericThicknessWithoutExtraWords() throws {
        let house = house(),before = house
        var renderer = PlanRenderer();renderer.options.locale = english;renderer.options.unit = .millimeters
        let pdf = renderer.pdfData(house,title:"Dimension sample")
        let text = try XCTUnwrap(PDFDocument(data:pdf)?.string)
        XCTAssertTrue(text.contains("240 mm"));XCTAssertFalse(text.contains("Thickness"));XCTAssertFalse(text.contains("verified"))
        let svg = SVGExporter(locale:english,unit:.millimeters).data(for:house)
        let dxf = DXFExporter(locale:english,unit:.millimeters).data(for:house)
        for data in [svg,dxf] {
            let text = String(decoding:data,as:UTF8.self)
            XCTAssertTrue(text.contains("240 mm"));XCTAssertFalse(text.contains("Thickness"));XCTAssertFalse(text.contains("verified"))
        }
        XCTAssertTrue(String(decoding:svg,as:UTF8.self).contains("data-role=\"wall-thickness-value\""))
        XCTAssertEqual(house,before)
        if let root = ProcessInfo.processInfo.environment["DWALK_THICKNESS_DRAWING_FIXTURE"] {
            let folder = URL(fileURLWithPath:root,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try pdf.write(to:folder.appendingPathComponent("thickness.pdf"))
            try svg.write(to:folder.appendingPathComponent("thickness.svg"))
            try dxf.write(to:folder.appendingPathComponent("thickness.dxf"))
        }
    }
}
