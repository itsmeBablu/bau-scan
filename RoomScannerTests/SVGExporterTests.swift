import XCTest
@testable import RoomScanner

final class SVGExporterTests: XCTestCase {
    func testAcceptedStairVoidRoofWindowAndBeamSurviveSVGWithoutChangingSource() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let house = House(room:room),before = house,center = room.transform.apply(room.floorBounds.center)
        let footprint:[Point2D] = [.init(x:center.x-0.5,y:center.y-0.5),.init(x:center.x+0.5,y:center.y-0.5),.init(x:center.x+0.5,y:center.y+0.5),.init(x:center.x-0.5,y:center.y+0.5)]
        let void = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:footprint,sourceElementIDs:[])
        var beam = void;beam.id = UUID();beam.kind = .overheadBeam
        let window = InclinedOpening(id:UUID(),hostFaceID:UUID(),corners:footprint.map { .init(x:$0.x,y:2+$0.y*0.2,z:-$0.y) },confirmed:true)
        var candidate = window;candidate.id = UUID();candidate.confirmed = false
        let svg = SVGExporter(locale:Locale(identifier:"en")).svg(for:house,architecturalFeatures:[void,beam],roofWindows:[window,candidate])
        let parser = XMLParser(data:Data(svg.utf8)),floorPolygons = FloorPolygonReader();parser.delegate = floorPolygons
        XCTAssertTrue(parser.parse())
        XCTAssertEqual(floorPolygons.area/1_000_000,ArchitecturalFloorArea.net(room:room,features:[void]),accuracy:0.001)
        for id in [void.id,beam.id,window.id] { XCTAssertTrue(svg.contains(id.uuidString)) }
        XCTAssertFalse(svg.contains(candidate.id.uuidString))
        for group in ["roof-windows","stairs","overhead"] { XCTAssertTrue(svg.contains("<g id=\""+group+"\">")) }
        XCTAssertEqual(house,before)
    }

    private final class FloorPolygonReader:NSObject,XMLParserDelegate {
        var area = 0.0
        func parser(_ parser:XMLParser,didStartElement elementName:String,namespaceURI:String?,qualifiedName qName:String?,attributes:[String:String]) {
            guard elementName == "polygon",attributes["data-role"] == "room-floor",let text = attributes["points"] else { return }
            let points = text.split(separator:" ").compactMap { pair -> Point2D? in
                let values = pair.split(separator:",").compactMap { Double($0) }
                guard values.count == 2 else { return nil };return .init(x:values[0],y:values[1])
            }
            area += Polygon2D.area(points)
        }
    }
    func testUnnamedRoomLabelAndAreaUseTheRequestedLocaleWithoutChangingTheScan() {
        var plan = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:" \n")
        plan.label = .unidentified
        let original = plan
        let german = SVGExporter(locale:Locale(identifier:"de_DE")).svg(for:House(room:plan))
        XCTAssertTrue(german.contains(">Raum</text>"))
        XCTAssertTrue(german.contains(MeasurementFormat.squareMeters(Polygon2D.area(plan.floorPolygon),locale:Locale(identifier:"de_DE"))))
        XCTAssertTrue(SVGExporter(locale:Locale(identifier:"en_GB")).svg(for:House(room:plan)).contains(">Room</text>"))
        XCTAssertEqual(plan,original)
        plan.floorPolygon = []
        XCTAssertTrue(SVGExporter(locale:Locale(identifier:"de_DE")).svg(for:House(room:plan)).contains("Fläche nicht verfügbar"))
    }

    private var house: House { House(room: FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon")) }

    func testIsWellFormedXML() {
        let data = SVGExporter(locale: Locale(identifier: "fr_FR")).data(for: house)
        let parser = XMLParser(data: data)
        XCTAssertTrue(parser.parse(), "XML invalide : \(parser.parserError?.localizedDescription ?? "")")
    }

    func testMillimetreViewBoxMatchesBounds() throws {
        let svg = SVGExporter().svg(for: house)
        // 4 x 3 m + two 0.85 m dimension lanes, in actual millimetres.
        XCTAssertTrue(svg.contains("width=\"5700mm\" height=\"4700mm\""), svg.prefix(300).description)
        XCTAssertTrue(svg.contains("viewBox=\"0 0 5700 4700\""))
    }

    func testLayersAndEntities() {
        let svg = SVGExporter(locale: Locale(identifier: "en_US")).svg(for: house)
        for id in ["floors", "walls", "doors", "windows", "openings", "objects", "dimensions", "text"] {
            XCTAssertTrue(svg.contains("<g id=\"\(id)\">"), id)
        }
        XCTAssertEqual(svg.components(separatedBy: "stroke-dasharray=\"50 40\"").count - 1, 1, "un arc de porte")
        XCTAssertGreaterThan(svg.components(separatedBy: "<polygon ").count - 1, 2, "floor, object and resolved wall footprints")
        XCTAssertTrue(svg.contains("4") && (svg.contains("mm") || svg.contains("m") || svg.contains("cm")), "cote du grand mur")
        XCTAssertTrue(svg.contains("Table"))
        XCTAssertTrue(svg.contains("Salon"), "nom de la pièce dans le calque text")
        XCTAssertTrue(svg.contains("m²"), "surface m² dans le calque text")
        XCTAssertTrue(svg.contains("BRH:"), "hauteur d'allège BRH de la fenêtre")
    }

    func testEmptyHouseProducesValidDocument() {
        let empty = House(name: "Vide", stories: [])
        XCTAssertTrue(XMLParser(data: SVGExporter().data(for: empty)).parse())
    }
}
