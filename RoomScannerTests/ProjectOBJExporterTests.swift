import XCTest
import ModelIO
@testable import RoomScanner

final class ProjectOBJExporterTests:XCTestCase {
    func testCombinedBuildingKeepsFloorElevationAndOffsetsAllIndices() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let lower = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        var upper = lower;upper.id = UUID();upper.name = "Attic";upper.order = 1;upper.elevation = 6
        upper.house.stories[0].rooms[0].id = UUID()
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:1,z:0),.init(x:2,y:3,z:0),.init(x:0,y:1,z:0)],inferred:false)
        upper.envelope = .init(faces:[face])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[upper,lower],unresolved:[]),before = upper
        let text = String(decoding:try ProjectOBJExporter.data(revision,projectName:"House"),as:UTF8.self)
        var vertices = 0,normals = 0,atticFace = false,heights:[Double] = []
        for line in text.split(separator:"\n") {
            if line.hasPrefix("v ") { vertices += 1;if atticFace { heights.append(try XCTUnwrap(Double(line.split(separator:" ")[2]))) } }
            if line.hasPrefix("vn ") { normals += 1 }
            if line.hasPrefix("g "),line.contains(face.id.uuidString) { atticFace = true }
            if line.hasPrefix("f ") || line.hasPrefix("l ") {
                for token in line.split(separator:" ").dropFirst() {
                    let values = token.split(separator:"/",omittingEmptySubsequences:false)
                    let index = try XCTUnwrap(Int(values[0]));XCTAssertTrue((1...vertices).contains(index))
                    if values.count == 3 { XCTAssertTrue((1...normals).contains(try XCTUnwrap(Int(values[2])))) }
                }
            }
        }
        XCTAssertTrue(text.contains("floor_"+lower.id.uuidString));XCTAssertTrue(text.contains("floor_"+upper.id.uuidString))
        // Inspect the per-floor source as an independent offset reference.
        let upperText = String(decoding:try ProjectOBJExporter.data(upper,projectName:"House"),as:UTF8.self)
        let ys = upperText.split(separator:"\n").filter {$0.hasPrefix("v ")}.compactMap { Double($0.split(separator:" ")[2]) }
        XCTAssertEqual(ys.max(),9);XCTAssertEqual(upper,before)
        XCTAssertEqual(try ProjectOBJExporter.data(revision,projectName:"House"),Data(text.utf8))
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".obj")
        defer { try? FileManager.default.removeItem(at:output) }
        try Data(text.utf8).write(to:output)
        let imported = MDLAsset(url:output)
        let meshes = imported.childObjects(of:MDLMesh.self).compactMap { $0 as? MDLMesh }
        XCTAssertFalse(meshes.isEmpty,"A native reader must load the combined building, not only its text indices")
        var importedYs:[Float] = []
        for mesh in meshes {
            let positions = try XCTUnwrap(mesh.vertexAttributeData(forAttributeNamed:MDLVertexAttributePosition,as:.float3))
            for i in 0..<mesh.vertexCount {
                importedYs.append(positions.dataStart.advanced(by:i*positions.stride).assumingMemoryBound(to:Float.self)[1])
            }
        }
        XCTAssertEqual(try XCTUnwrap(importedYs.max()),9,accuracy:0.0001)
        XCTAssertLessThan(try XCTUnwrap(importedYs.min()),0)
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try Data(text.utf8).write(to:folder.appendingPathComponent("combined-gable-building.obj"))
            try JSONEncoder().encode(revision).write(to:folder.appendingPathComponent("combined-gable-building.json"))
            try ProjectUSDCExporter.write(revision,to:folder.appendingPathComponent("combined-gable-building.usdc"))
            try RevitIFCExporter.export(projectLayout:revision,projectName:"House").write(to:folder.appendingPathComponent("combined-gable-building.ifc"))
        }
    }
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
