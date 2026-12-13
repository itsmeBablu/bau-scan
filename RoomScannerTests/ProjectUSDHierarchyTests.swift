import XCTest
import SceneKit
#if canImport(USDKit)
import USDKit
#endif
@testable import RoomScanner

final class ProjectUSDHierarchyTests:XCTestCase {
    func testNativeAtticFilesRetainCutFaceAndWindowForIndependentInspection() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:2,elevation:6,house:House(room:room),sources:[],envelope:.init(faces:[face]),inclinedOpenings:[window])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])

        for ext in ["usdc","usdz"] {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+"."+ext)
            defer { try? FileManager.default.removeItem(at:url) }
            try ProjectUSDCExporter.write(revision,to:url)
            let imported = try SCNScene(url:url,options:nil)
            let parent = try XCTUnwrap(imported.rootNode.childNode(withName:ProjectUSDCExporter.name("floor_"+floor.id.uuidString),recursively:true))
            let envelope = try XCTUnwrap(parent.childNode(withName:"interior_envelope",recursively:false))
            let surface = try XCTUnwrap(envelope.childNode(withName:ProjectUSDCExporter.name("face_"+face.id.uuidString),recursively:false))
            XCTAssertNotNil(surface.geometry)
            XCTAssertEqual(Double(surface.boundingBox.min.y),6,accuracy:0.0001)
            XCTAssertEqual(Double(surface.boundingBox.max.y),10,accuracy:0.0001)
            XCTAssertNotNil(envelope.childNode(withName:ProjectUSDCExporter.name("roof_window_"+window.id.uuidString),recursively:false)?.geometry)
            if let output = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let folder = URL(fileURLWithPath:output,isDirectory:true)
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                try Data(contentsOf:url).write(to:folder.appendingPathComponent("attic-hierarchy."+ext),options:.atomic)
                try JSONEncoder().encode(revision).write(to:folder.appendingPathComponent("attic-hierarchy.json"),options:.atomic)
                let mesh = ProjectArchitecturalMesh.build(floor)
                let floorName = ProjectUSDCExporter.name("floor_"+floor.id.uuidString)
                var expected:[[String:Any]] = Array(Set(mesh.groups.map(\.name))).sorted().map { key in
                    let parts = key.components(separatedBy:"/")
                    let indices = mesh.groups.filter { $0.name == key }.flatMap { mesh.triangles[$0.triangles] }.flatMap { [$0.x,$0.y,$0.z] }
                    let p = indices.map { mesh.positions[Int($0)] }
                    return ["floor":floorName,"room":ProjectUSDCExporter.name("room_"+room.id.uuidString),
                            "element":ProjectUSDCExporter.name(parts[2]),"triangles":indices.count/3,
                            "min":[p.map(\.x).min()!,p.map(\.y).min()!+6,p.map(\.z).min()!],
                            "max":[p.map(\.x).max()!,p.map(\.y).max()!+6,p.map(\.z).max()!]]
                }
                // Known asymmetric vertical extent and analytic cut area,
                // independent of the triangulation used by the native writer.
                expected.append(["floor":floorName,"room":"interior_envelope","element":ProjectUSDCExporter.name("face_"+face.id.uuidString),"area":15*sqrt(2.0),"min":[0,6,0],"max":[4,10,4]])
                try JSONSerialization.data(withJSONObject:expected,options:[.sortedKeys,.prettyPrinted]).write(to:folder.appendingPathComponent("attic-hierarchy-expected.json"),options:.atomic)
            }
        }
    }
    func testUnconfirmedWindowDoesNotBecomeAnAcceptedUSDNodeOrDXFSymbol() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:4,z:4),.init(x:0,y:4,z:4)],inferred:false)
        var window = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1,z:1),.init(x:2,y:1,z:1),.init(x:2,y:2,z:2),.init(x:1,y:2,z:2)],confirmed:false)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[],envelope:.init(faces:[face]),inclinedOpenings:[window])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let unconfirmed = try ProjectUSDCExporter.makeScene(revision)
        let name = ProjectUSDCExporter.name("roof_window_"+window.id.uuidString)
        XCTAssertNil(unconfirmed.rootNode.childNode(withName:name,recursively:true))
        let writer = DXFExporter()
        XCTAssertEqual(writer.dxf(for:floor.house,roofWindows:[window]),writer.dxf(for:floor.house))
        window.confirmed = true;floor.inclinedOpenings = [window]
        let accepted = try ProjectUSDCExporter.makeScene(.init(projectID:revision.projectID,revision:2,floors:[floor],unresolved:[]))
        XCTAssertNotNil(accepted.rootNode.childNode(withName:name,recursively:true)?.geometry)
        XCTAssertNotEqual(writer.dxf(for:floor.house,roofWindows:[window]),writer.dxf(for:floor.house))
        XCTAssertFalse(try XCTUnwrap(revision.floors[0].inclinedOpenings?.first).confirmed)
    }
    func testDirectHierarchyPreservesResolvedTriangleCountAndRoomIdentity() throws {
        let house = try HouseBuilder().build(from:SyntheticRooms.twoRoomApartment(),name:"Apartment")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Upper",order:1,elevation:6,house:house,sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let scene = try ProjectUSDCExporter.makeScene(revision)
        let parent = try XCTUnwrap(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("floor_"+floor.id.uuidString),recursively:false))
        var triangles = 0
        for room in house.allRooms {
            let node = try XCTUnwrap(parent.childNode(withName:ProjectUSDCExporter.name("room_"+room.id.uuidString),recursively:false))
            XCTAssertFalse(node.childNodes.isEmpty)
            XCTAssertEqual(Set(node.childNodes.compactMap(\.name)).count,node.childNodes.count)
            for child in node.childNodes {
                let geometry = try XCTUnwrap(child.geometry)
                triangles += geometry.elements.reduce(0) { $0+$1.primitiveCount }
            }
        }
        XCTAssertEqual(triangles,PlanMeshBuilder().build(floor.architecturalHouse).triangles.count)
        XCTAssertEqual(revision.floors[0].house,house)
    }
    func testCompactBuffersIgnoreDistantUnusedVerticesAndJoinDisjointRanges() throws {
        var mesh = TriangleMesh()
        mesh.addTriangle(.init(0,0,0),.init(1,0,0),.init(0,1,0))
        mesh.addTriangle(.init(100,100,100),.init(101,100,100),.init(100,101,100))
        mesh.addTriangle(.init(0,0,1),.init(1,0,1),.init(0,1,1))
        let node = SCNNode(geometry:try ProjectUSDCExporter.geometry(mesh,ranges:[0..<1,2..<3]))
        XCTAssertEqual(node.geometry?.elements.first?.primitiveCount,2)
        XCTAssertEqual(node.geometry?.sources(for:.vertex).first?.vectorCount,6)
        XCTAssertEqual(Double(node.boundingBox.max.x),1,accuracy:0.0001)
        XCTAssertThrowsError(try ProjectUSDCExporter.geometry(mesh,ranges:[0..<4]))
        mesh.triangles[0].x = 999
        XCTAssertThrowsError(try ProjectUSDCExporter.geometry(mesh,ranges:[0..<1]))
    }
    func testNativeFilesKeepFloorRoomAndElementPathsAndElevations() throws {
        let house = try HouseBuilder().build(from:SyntheticRooms.twoRoomApartment(),name:"Apartment")
        let lower = ProjectLayoutRevision.Floor(id:UUID(),name:"Cellar",order:-1,elevation:-2.8,house:house,sources:[])
        let upper = ProjectLayoutRevision.Floor(id:UUID(),name:"Upper",order:2,elevation:6,house:house,sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[upper,lower],unresolved:[])
        for ext in ["usdc","usdz"] {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+"."+ext)
            defer { try? FileManager.default.removeItem(at:file) }
            try ProjectUSDCExporter.write(revision,to:file)
            let scene = try SCNScene(url:file,options:nil)
            for floor in revision.floors {
                let root = try XCTUnwrap(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("floor_"+floor.id.uuidString),recursively:true))
                let mesh = PlanMeshBuilder().traceable(floor.architecturalHouse,floorID:floor.id,floorName:floor.name)
                for room in house.allRooms {
                    let node = try XCTUnwrap(root.childNode(withName:ProjectUSDCExporter.name("room_"+room.id.uuidString),recursively:false))
                    for group in mesh.groups where group.name.components(separatedBy:"/")[1].hasPrefix("room_"+room.id.uuidString+"_") {
                        let element = try XCTUnwrap(node.childNode(withName:ProjectUSDCExporter.name(group.name.components(separatedBy:"/")[2]),recursively:false))
                        XCTAssertNotNil(element.geometry)
                    }
                }
                let bottom = try XCTUnwrap(mesh.positions.map(\.y).min())+Float(floor.elevation ?? 0)
                XCTAssertEqual(Double(root.boundingBox.min.y),Double(bottom),accuracy:0.001)
            }
            if let output = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let folder = URL(fileURLWithPath:output,isDirectory:true)
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                let target = folder.appendingPathComponent("direct-hierarchy."+ext)
                if FileManager.default.fileExists(atPath:target.path) { try FileManager.default.removeItem(at:target) }
                try FileManager.default.copyItem(at:file,to:target)
                try JSONEncoder().encode(revision).write(to:folder.appendingPathComponent("direct-hierarchy.json"))
                let expected:[[String:Any]] = revision.floors.flatMap { floor in
                    let mesh = ProjectArchitecturalMesh.build(floor)
                    let keys = Array(Set(mesh.groups.map(\.name))).sorted()
                    return keys.map { key -> [String:Any] in
                        let parts = key.components(separatedBy:"/")
                        let indices = mesh.groups.filter { $0.name == key }.flatMap { mesh.triangles[$0.triangles] }.flatMap { [$0.x,$0.y,$0.z] }
                        let p = indices.map { mesh.positions[Int($0)] },elevation = Float(floor.elevation ?? 0)
                        return ["floor":ProjectUSDCExporter.name("floor_"+floor.id.uuidString),
                                "room":ProjectUSDCExporter.name("room_"+String(parts[1].dropFirst(5).prefix(36))),
                                "element":ProjectUSDCExporter.name(parts[2]),"triangles":indices.count/3,
                                "min":[p.map(\.x).min()!,p.map(\.y).min()!+elevation,p.map(\.z).min()!],
                                "max":[p.map(\.x).max()!,p.map(\.y).max()!+elevation,p.map(\.z).max()!]]
                    }
                }
                try JSONSerialization.data(withJSONObject:expected,options:[.sortedKeys,.prettyPrinted]).write(to:folder.appendingPathComponent("direct-hierarchy-expected.json"))
            }
        }
    }
}

extension ProjectUSDHierarchyTests {
    func testMultiPitchRoofAndSevenSidedGablesRetainPolygonWindowAcrossNativeExports() throws {
        var floorBuilder = FloorPlanBuilder();floorBuilder.alignToLongestWall = false
        let room = floorBuilder.build(from:SyntheticRooms.rectangularRoom(origin:.init(x:-2,y:-5),width:4,depth:5),name:"Training room")
        let tops:[(Double,Double)] = [(-2,1),(-1,2.5),(0,3),(1,2.5),(2,1)]
        func point(_ x:Double,_ y:Double,_ z:Double) -> TechnicalPoint3 { .init(x:x,y:y,z:z) }
        func face(_ kind:ArchitecturalEnvelope.Face.Kind,_ p:[TechnicalPoint3]) -> ArchitecturalEnvelope.Face { .init(id:UUID(),kind:kind,vertices:p,inferred:false) }
        let profile = [point(-2,0,0),point(2,0,0)]+tops.reversed().map { point($0.0,$0.1,0) }
        var faces = [face(.floor,[point(-2,0,0),point(2,0,0),point(2,0,5),point(-2,0,5)]),
                     face(.wall,Array(profile.reversed())),face(.wall,profile.map { point($0.x,$0.y,5) }),
                     face(.wall,[point(-2,0,0),point(-2,0,5),point(-2,1,5),point(-2,1,0)]),
                     face(.wall,[point(2,0,0),point(2,1,0),point(2,1,5),point(2,0,5)])]
        for i in 0..<4 {
            let a = tops[i],b = tops[i+1]
            faces.append(face(.slope,[point(a.0,a.1,0),point(a.0,a.1,5),point(b.0,b.1,5),point(b.0,b.1,0)]))
        }
        let envelope = ArchitecturalEnvelope(faces:faces)
        XCTAssertEqual(try XCTUnwrap(envelope.analyze().volume),45,accuracy:1e-8)
        XCTAssertEqual(faces[1].vertices.count,7)
        XCTAssertEqual(faces.filter {$0.kind == .slope}.count,4)
        func pane(_ x:Double,_ z:Double) -> TechnicalPoint3 { point(x,1+1.5*(x+2),z) }
        let opening = InclinedOpening(id:UUID(),hostFaceID:faces[5].id,corners:[pane(-1.85,1),pane(-1.25,1),pane(-1.25,2),pane(-1.55,2.3),pane(-1.85,2)],confirmed:true,polygonal:true)
        _ = try opening.measure(host:faces[5])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Multi-pitch attic",order:2,elevation:6,house:House(room:room),sources:[],envelope:envelope,inclinedOpenings:[opening])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        // This complete four-slope envelope must drive the IFC space rather
        // than a rectangular prism based on the room's wall-height surrogate.
        if floor.name == "Multi-pitch attic" {
            let model = IFCModel(options:.init(),key:"multipitch-space",name:"Test")
            XCTAssertNotNil(RevitEnvelopeMapper.closedSpaceShape(floor,model:model))
            for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
                var options = RevitExportOptions();options.schema = schema
                let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"Multi-pitch",options:options)
                XCTAssertTrue(String(decoding:data,as:UTF8.self).contains("IFCQUANTITYVOLUME('NetVolume',$,$,45."))
            }
        }
        let scene = try ProjectUSDCExporter.makeScene(revision)
        XCTAssertEqual(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("roof_window_"+opening.id.uuidString),recursively:true)?.geometry?.elements.first?.primitiveCount,3)
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let folder = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try JSONEncoder().encode(revision).write(to:folder.appendingPathComponent("multipitch-layout.json"))
            for ext in ["usdc","usdz"] { try ProjectUSDCExporter.write(revision,to:folder.appendingPathComponent("multipitch."+ext)) }
            try ProjectOBJExporter.data(revision,projectName:"Commercial attic").write(to:folder.appendingPathComponent("multipitch.obj"))
            var expected:[[String:Any]] = [["floor":ProjectUSDCExporter.name("floor_"+floor.id.uuidString),"room":"interior_envelope","element":ProjectUSDCExporter.name("face_"+faces[5].id.uuidString),"area":(5-0.69)*sqrt(3.25),"min":[-2,7,0],"max":[-1,8.5,5]]]
            let mesh = ProjectArchitecturalMesh.build(floor)
            for group in mesh.groups {
                let parts = group.name.components(separatedBy:"/")
                let indices = mesh.triangles[group.triangles].flatMap { [$0.x,$0.y,$0.z] }
                let vertices = indices.map { mesh.positions[Int($0)] }
                expected.append(["floor":ProjectUSDCExporter.name("floor_"+floor.id.uuidString),"room":ProjectUSDCExporter.name("room_"+room.id.uuidString),"element":ProjectUSDCExporter.name(parts[2]),"triangles":indices.count/3,"min":[vertices.map(\.x).min()!,vertices.map(\.y).min()!+6,vertices.map(\.z).min()!],"max":[vertices.map(\.x).max()!,vertices.map(\.y).max()!+6,vertices.map(\.z).max()!]])
            }
            try JSONSerialization.data(withJSONObject:expected,options:[.sortedKeys]).write(to:folder.appendingPathComponent("multipitch-expected.json"))
            for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
                var options = RevitExportOptions();options.schema = schema
                try RevitIFCExporter.export(projectLayout:revision,projectName:"Commercial attic",options:options).write(to:folder.appendingPathComponent(schema == .ifc4 ? "multipitch-ifc4.ifc" : "multipitch-ifc2x3.ifc"))
            }
        }
    }
}


extension ProjectUSDHierarchyTests {
    func testNativeFilesAuthorMaterialBindingSchemaAndMetreMetadata() throws {
        #if canImport(USDKit)
        guard #available(macOS 27.0,iOS 27.0,macCatalyst 27.0,*) else { throw XCTSkip("Public USDKit export is unavailable on this runtime") }
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Floor",order:1,elevation:3,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:folder) }
        for ext in ["usdc","usdz"] {
            let url = folder.appendingPathComponent("Floor."+ext)
            try ProjectUSDCExporter.write(revision,to:url)
            let stage = try USDStage.open(url)
            XCTAssertTrue(stage.hasAuthoredMetersPerUnit)
            XCTAssertEqual(stage.metersPerUnit,1)
            XCTAssertEqual(stage.upAxis,"Y")
            let bound = stage.descendants.filter { $0.hasRelationship(named:"material:binding") }
            XCTAssertFalse(bound.isEmpty)
            for prim in bound { XCTAssertTrue(prim.hasAPISchema("MaterialBindingAPI")) }
        }
        #else
        throw XCTSkip("Build SDK has no public USDKit")
        #endif
    }

    func testUnsupportedNativeExtensionDoesNotTouchExistingDestination() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".obj")
        defer { try? FileManager.default.removeItem(at:url) }
        let bytes = Data("existing OBJ delivery".utf8);try bytes.write(to:url)
        XCTAssertThrowsError(try ProjectUSDCExporter.write(revision,to:url))
        XCTAssertEqual(try Data(contentsOf:url),bytes)
    }
}
