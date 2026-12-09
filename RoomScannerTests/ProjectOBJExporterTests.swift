import XCTest
@testable import RoomScanner

final class ProjectOBJExporterTests:XCTestCase {
    func testMainOBJIncludesSlopedFaceAndWindowWithOffsetIndicesAndElevationOnce() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        let opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:2,elevation:6,house:House(room:room),sources:[],envelope:.init(faces:[face]),inclinedOpenings:[opening])
        let original = floor,text = String(decoding:try ProjectOBJExporter.data(floor,projectName:"House"),as:UTF8.self)
        let count = ProjectArchitecturalMesh.build(floor).positions.count
        let lines = text.components(separatedBy:"\n")
        let vertices = lines.filter { $0.hasPrefix("v ") }.map { $0.split(separator:" ").dropFirst().compactMap { Double($0) } }
        XCTAssertTrue(text.contains("/interior_envelope/face_"+face.id.uuidString))
        XCTAssertTrue(text.contains("/interior_envelope/roof_window_"+opening.id.uuidString))
        XCTAssertGreaterThan(vertices.count,count)
        XCTAssertEqual(vertices.dropFirst(count).map { $0[1] }.min(),6)
        XCTAssertEqual(vertices.dropFirst(count).map { $0[1] }.max(),10)
        let envelopeStart = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("g ") && $0.contains("/interior_envelope/") })
        for line in lines[envelopeStart...] where line.hasPrefix("f ") || line.hasPrefix("l ") {
            let indices = line.split(separator:" ").dropFirst().compactMap { Int($0) }
            XCTAssertTrue(indices.allSatisfy { $0 > count && $0 <= vertices.count })
        }
        XCTAssertEqual(floor,original)
        XCTAssertEqual(try ProjectOBJExporter.data(floor,projectName:"House"),Data(text.utf8))
    }
    func testNoEnvelopeKeepsExistingResolvedMeshBytes() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        XCTAssertEqual(try ProjectOBJExporter.data(floor,projectName:"House"),MeshWriters.obj(ProjectArchitecturalMesh.build(floor),name:"House — Ground"))
    }
    func testUnconfirmedWindowIsRetainedAsEvidenceButNotExportedAsAcceptedGeometry() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:false)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[],envelope:.init(faces:[face]),inclinedOpenings:[window])
        let text = String(decoding:try ProjectOBJExporter.data(floor,projectName:"House"),as:UTF8.self)
        XCTAssertFalse(text.contains("roof_window_"+window.id.uuidString))
        let polygons = try EnvelopeOpeningCuts.polygons(face:face,openings:[window])
        XCTAssertEqual(polygons.reduce(0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:$1,inferred:false).area },face.area,accuracy:1e-8)
        XCTAssertTrue(ProjectFloorReview.messages(floor).contains { $0.contains(window.id.uuidString) && $0.contains("need confirmation") })
        XCTAssertEqual(floor.inclinedOpenings,[window])
    }
}
