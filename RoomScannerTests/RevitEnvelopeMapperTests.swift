import XCTest
@testable import RoomScanner
final class RevitEnvelopeMapperTests:XCTestCase {
    func testAtticFaceIdentitySurfaceAndStoreyContainment() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[])
        floor.envelope = .init(faces:[face])
        let data = try RevitIFCExporter.export(house:floor.house,envelopeFloor:floor)
        let text = try XCTUnwrap(String(data:data,encoding:.utf8))
        XCTAssertTrue(text.contains("IFCFACEBASEDSURFACEMODEL"))
        XCTAssertTrue(text.contains("IFCCONNECTEDFACESET"))
        XCTAssertTrue(text.contains("IFCRELCONTAINEDINSPATIALSTRUCTURE"))
        XCTAssertTrue(text.contains(IFCWriter.guid(face.id.uuidString)))
        XCTAssertTrue(text.contains(face.id.uuidString))
        XCTAssertEqual(data,try RevitIFCExporter.export(house:floor.house,envelopeFloor:floor))
    }
}

extension RevitEnvelopeMapperTests {
    func testCombinedProjectKeepsNamedStoreysAndStableFloorIdentities() throws {
        let roomA = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Lower room")
        var roomB = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Upper room")
        roomB.id = UUID()
        let lower = ProjectLayoutRevision.Floor(id:UUID(),name:"Keller",order:-1,elevation:-2.8,house:House(room:roomA),sources:[])
        var upper = ProjectLayoutRevision.Floor(id:UUID(),name:"Dachgeschoss",order:3,elevation:6,house:House(room:roomB),sources:[])
        upper.envelope = .init(faces:[.init(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:4,floors:[upper,lower],unresolved:[])
        let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"Villa")
        let text = String(decoding:data,as:UTF8.self)
        let storeys = text.components(separatedBy:"\n").filter { $0.contains("=IFCBUILDINGSTOREY(") }
        XCTAssertEqual(storeys.count,2)
        XCTAssertTrue(storeys[0].contains("Keller"));XCTAssertTrue(storeys[0].contains("-2.8"))
        XCTAssertTrue(storeys[1].contains("Dachgeschoss"));XCTAssertTrue(storeys[1].contains(",6."))
        XCTAssertTrue(storeys[0].contains(IFCWriter.guid(lower.id.uuidString)))
        XCTAssertTrue(storeys[1].contains(IFCWriter.guid(upper.id.uuidString)))
        XCTAssertTrue(text.contains(roomA.id.uuidString));XCTAssertTrue(text.contains(roomB.id.uuidString))
        XCTAssertEqual(data,try RevitIFCExporter.export(projectLayout:revision,projectName:"Villa"))
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let root = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
            try data.write(to:root.appendingPathComponent("combined-project.ifc"))
        }
    }
}

extension RevitEnvelopeMapperTests {
    func testRoofWindowIsSemanticAndVoidsItsObservedHost() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:2.2,z:1.2),.init(x:1,y:2.2,z:1.2)],confirmed:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[],envelope:.init(faces:[host]),inclinedOpenings:[window])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:2,floors:[floor],unresolved:[])
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"Attic",options:options)
            let text = String(decoding:data,as:UTF8.self)
            XCTAssertTrue(text.contains(".ROOF."));XCTAssertTrue(text.contains("IFCRELVOIDSELEMENT"));XCTAssertTrue(text.contains("IFCRELFILLSELEMENT"))
            XCTAssertTrue(text.contains(IFCWriter.guid(window.id.uuidString)))
            XCTAssertTrue(text.contains("HostFaceID"));XCTAssertTrue(text.contains("structural thickness unknown"))
            if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let root = URL(fileURLWithPath:inspection,isDirectory:true)
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                try data.write(to:root.appendingPathComponent("roof-window-"+schema.rawValue+".ifc"))
            }
        }
    }
}
