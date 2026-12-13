import XCTest
@testable import RoomScanner
final class EnvelopeOpeningCutsTests:XCTestCase {
    func testConcaveInclinedFaceRetainsNotchAndConfirmedWindow() throws {
        // L-shaped slope, y=z: projected area 7, actual area 7*sqrt(2).
        // The 0.5 by 0.5 projected window removes 0.25*sqrt(2).
        let outline:[Point2D] = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:1),.init(x:1,y:1),.init(x:1,y:4),.init(x:0,y:4)]
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:outline.map { .init(x:$0.x,y:$0.y,z:$0.y) },inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:0.25,y:0.25,z:0.25),.init(x:0.75,y:0.25,z:0.25),.init(x:0.75,y:0.75,z:0.75),.init(x:0.25,y:0.75,z:0.75)],confirmed:true)
        for vertices in [face.vertices,Array(face.vertices.reversed())] {
            var host = face;host.vertices = vertices
            let pieces = try EnvelopeOpeningCuts.polygons(face:host,openings:[window])
            let area = pieces.reduce(0.0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:$1,inferred:false).area }
            XCTAssertEqual(area,6.75*sqrt(2),accuracy:1e-8)
            for polygon in pieces {
                XCTAssertTrue(polygon.allSatisfy { $0.x <= 1+1e-8 || $0.z <= 1+1e-8 })
            }
        }
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
            let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:2,elevation:6,house:House(room:room),sources:[],envelope:.init(faces:[face]),inclinedOpenings:[window])
            let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
            try JSONEncoder().encode(revision).write(to:folder.appendingPathComponent("concave-attic.json"))
            try ProjectOBJExporter.data(revision,projectName:"Attic").write(to:folder.appendingPathComponent("concave-attic.obj"))
            for ext in ["usdc","usdz"] { try ProjectUSDCExporter.write(revision,to:folder.appendingPathComponent("concave-attic."+ext)) }
            for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
                var options = RevitExportOptions();options.schema = schema
                try RevitIFCExporter.export(projectLayout:revision,projectName:"Attic",options:options).write(to:folder.appendingPathComponent("concave-attic-"+schema.rawValue+".ifc"))
            }
        }
    }
    func testRoofWindowRemovesActualInclinedArea() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        let opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:true)
        let polygons = try EnvelopeOpeningCuts.polygons(face:face,openings:[opening])
        let area = polygons.reduce(0.0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:$1,inferred:false).area }
        XCTAssertEqual(area,15*sqrt(2),accuracy:1e-8)
    }
}
