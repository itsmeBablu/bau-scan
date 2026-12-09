import XCTest
@testable import RoomScanner

final class ObservedStairSurfaceTests:XCTestCase {
    func testLevelLandingAndVoidPartitionTheFloorOnceInBothIFCSchemas() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let center = room.transform.apply(room.floorBounds.center)
        func square(_ half:Double) -> [Point2D] {
            [.init(x:center.x-half,y:center.y-half),.init(x:center.x+half,y:center.y-half),.init(x:center.x+half,y:center.y+half),.init(x:center.x-half,y:center.y+half)]
        }
        let landing = ArchitecturalFeature(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:square(0.5),bottomAboveFloor:0,topAboveFloor:0,sourceElementIDs:[])
        let opening = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:square(0.25),sourceElementIDs:[])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"First",order:1,elevation:6,house:House(room:room),sources:[],architecturalFeatures:[landing,opening])
        let pieces = ArchitecturalFloorPieces.labelledPieces(house:floor.architecturalHouse,features:[landing,opening])
        let ordinaryArea = pieces.filter { $0.landingID == nil }.reduce(0) { $0+Polygon2D.area($1.polygon) }
        let polygons = RevitStairMapper.surfacePolygons(landing,observed:try XCTUnwrap(ObservedStairSurface.vertices(landing)),floorPieces:pieces)
        let landingArea = polygons.reduce(0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.floor,vertices:$1,inferred:false).area }
        XCTAssertEqual(landingArea,0.75,accuracy:1e-8)
        XCTAssertEqual(ordinaryArea+landingArea,floor.areas.netFloorArea,accuracy:1e-8)
        XCTAssertEqual(floor.house.allRooms[0],room)
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"House",options:options)
            let text = String(decoding:data,as:UTF8.self)
            let slabs = text.components(separatedBy:"\n").filter { $0.contains("=IFCSLAB(") }
            XCTAssertEqual(slabs.filter { $0.contains(".LANDING.") }.count,1)
            XCTAssertEqual(slabs.filter { $0.contains(".FLOOR.") }.count,1)
            XCTAssertTrue(text.contains("assumed room display slab thickness; not measured structural thickness"))
            XCTAssertTrue(text.contains("Confirmed landing stairwell opening"))
            XCTAssertEqual(data,try RevitIFCExporter.export(projectLayout:revision,projectName:"House",options:options))
            if let output = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let folder = URL(fileURLWithPath:output,isDirectory:true)
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                try data.write(to:folder.appendingPathComponent("landing-partition-"+schema.rawValue.lowercased()+".ifc"),options:.atomic)
            }
        }
    }
    func testElevatedLandingKeepsObservedHeightAndDoesNotOwnGroundFloorArea() throws {
        let feature = ArchitecturalFeature(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:[.zero,.init(x:1,y:0),.init(x:1,y:1),.init(x:0,y:1)],bottomAboveFloor:1.4,topAboveFloor:1.4,sourceElementIDs:[])
        let points = try XCTUnwrap(ObservedStairSurface.vertices(feature))
        XCTAssertEqual(RevitStairMapper.surfacePolygons(feature,observed:points,floorPieces:[]),[points])
        XCTAssertTrue(points.allSatisfy { $0.y == 1.4 })
    }
    private func flight() -> ArchitecturalFeature {
        .init(id:UUID(),kind:.stairFlight,source:.manuallyConfirmed,footprint:[.init(x:0,y:0),.init(x:1,y:0),.init(x:1,y:3),.init(x:0,y:3)],bottomAboveFloor:0,topAboveFloor:2.8,sourceElementIDs:[])
    }
    func testFlightEnvelopeRetainsIndependentEndpointHeightsAndUnknownTreads() throws {
        let feature = flight(),points = try XCTUnwrap(ObservedStairSurface.vertices(feature))
        XCTAssertEqual(points.map(\.y),[0,0,2.8,2.8])
        XCTAssertEqual(points.map(\.z),[0,0,-3,-3])
        var unknown = feature;unknown.topAboveFloor = nil
        XCTAssertNil(ObservedStairSurface.vertices(unknown))
        unknown = feature;unknown.source = .inferred
        XCTAssertNil(ObservedStairSurface.vertices(unknown))
    }
    func testSemanticIFCFlightIsNotFlattenedAndDoesNotInventRiserCount() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let feature = flight()
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Upper",order:1,elevation:3,house:House(room:room),sources:[],architecturalFeatures:[feature])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let text = String(decoding:try RevitIFCExporter.export(projectLayout:revision,projectName:"House",options:options),as:UTF8.self)
            XCTAssertTrue(text.contains("=IFCSTAIR("));XCTAssertTrue(text.contains("=IFCSTAIRFLIGHT("))
            let line = try XCTUnwrap(text.components(separatedBy:"\n").first(where:{$0.contains("=IFCSTAIRFLIGHT(")}))
            XCTAssertTrue(line.contains(",$,$,$,$"))
            XCTAssertTrue(text.contains("2.8"));XCTAssertTrue(text.contains("treads, risers and structural thickness unknown"))
        }
    }
}
