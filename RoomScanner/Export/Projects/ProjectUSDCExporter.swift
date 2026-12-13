import Foundation
import SceneKit
import simd
#if canImport(USDKit)
import USDKit
#endif

/// Direct native USD hierarchy; no lossy OBJ / material-subset bridge.
enum ProjectUSDCExporter {
    enum Failure:Error { case invalidOutput, invalidMesh }
    static func name(_ value:String) -> String {
        value.replacingOccurrences(of:"-",with:"_").replacingOccurrences(of:"+",with:"_plus_")
    }
    static var usesNativeMaterialSchemaWriter:Bool {
        #if canImport(USDKit)
        if #available(macOS 27.0,iOS 27.0,macCatalyst 27.0,*) { return true }
        #endif
        return false
    }
    static func write(_ revision:ProjectLayoutRevision,to destination:URL) throws {
        guard ["usdc","usdz"].contains(destination.pathExtension.lowercased()) else { throw Failure.invalidOutput }
        let scene = try makeScene(revision)
        #if canImport(USDKit)
        if #available(macOS 27.0,iOS 27.0,macCatalyst 27.0,*) {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("project-usd-"+UUID().uuidString,isDirectory:true)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            defer { try? FileManager.default.removeItem(at:folder) }
            let source = folder.appendingPathComponent(destination.deletingPathExtension().lastPathComponent).appendingPathExtension("usdc")
            guard scene.write(to:source,options:nil,delegate:nil,progressHandler:nil) else { throw Failure.invalidOutput }
            try writeMaterialSchemas(from:source,to:destination)
        } else {
            guard scene.write(to:destination,options:nil,delegate:nil,progressHandler:nil) else { throw Failure.invalidOutput }
        }
        #else
        guard scene.write(to:destination,options:nil,delegate:nil,progressHandler:nil) else { throw Failure.invalidOutput }
        #endif
        let handle = try FileHandle(forReadingFrom:destination);defer { try? handle.close() }
        let header = try handle.read(upToCount:8) ?? Data()
        guard destination.pathExtension.lowercased() == "usdz" ? header.starts(with:[0x50,0x4b,0x03,0x04]) : header == Data("PXR-USDC".utf8) else { throw Failure.invalidOutput }
    }
    #if canImport(USDKit)
    /// SceneKit's generated single-layer scene has correct geometry/units but
    /// omits MaterialBindingAPI. Author only that declaration using public USD
    /// APIs; no geometry conversion, rescaling or source-scan edits are involved.
    @available(macOS 27.0,iOS 27.0,macCatalyst 27.0,*)
    private static func writeMaterialSchemas(from source:URL,to destination:URL) throws {
        let stage = try USDStage.open(source)
        guard stage.hasAuthoredMetersPerUnit,abs(stage.metersPerUnit-1) < 1e-10,stage.upAxis == "Y" else { throw Failure.invalidOutput }
        for prim in stage.descendants where prim.hasRelationship(named:"material:binding") {
            if !prim.hasAPISchema("MaterialBindingAPI") { try prim.applyAPISchema("MaterialBindingAPI") }
            guard prim.hasAPISchema("MaterialBindingAPI") else { throw Failure.invalidOutput }
        }
        if destination.pathExtension.lowercased() == "usdz" {
            try stage.exportPackage(to:destination)
        } else {
            // This stage is authored by makeScene with no variants, references,
            // payloads or source layers; flattening preserves its named hierarchy.
            try stage.exportFlattened(to:destination)
        }
    }
    #endif
    static func makeScene(_ revision:ProjectLayoutRevision) throws -> SCNScene {
        try revision.validate()
        let scene = SCNScene()
        scene.setAttribute([SCNSceneSourceAssetUnitNameKey:"meter",SCNSceneSourceAssetUnitMeterKey:1.0],forKey:SCNSceneSourceAssetUnitKey)
        for floor in revision.floors.sorted(by:{ $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }) {
            let node = SCNNode();node.name = name("floor_"+floor.id.uuidString)
            let house = floor.architecturalHouse
            var mesh = ProjectArchitecturalMesh.build(floor)
            for i in mesh.positions.indices { mesh.positions[i].y += Float(floor.elevation ?? 0) }
            var rooms:[String:SCNNode] = [:]
            for room in house.allRooms {
                let key = "room_"+room.id.uuidString+"_"+ArchivePath.component(room.name)
                let child = SCNNode();child.name = name("room_"+room.id.uuidString)
                rooms[key] = child;node.addChildNode(child)
            }
            // Disconnected pieces of the same source become one semantic node.
            var ranges:[String:[Range<Int>]] = [:],order:[String] = [],covered = 0
            for group in mesh.groups {
                guard group.triangles.lowerBound == covered,group.triangles.upperBound <= mesh.triangles.count else { throw Failure.invalidMesh }
                covered = group.triangles.upperBound
                if ranges[group.name] == nil { order.append(group.name) }
                ranges[group.name,default:[]].append(group.triangles)
            }
            guard covered == mesh.triangles.count else { throw Failure.invalidMesh }
            for key in order {
                let path = key.components(separatedBy:"/")
                guard path.count == 3,let parent = rooms[path[1]],let parts = ranges[key] else { throw Failure.invalidMesh }
                let child = SCNNode(geometry:try geometry(mesh,ranges:parts));child.name = name(path[2]);parent.addChildNode(child)
            }
            if let envelope = floor.envelope {
                let parent = SCNNode();parent.name = "interior_envelope"
                for face in envelope.faces {
                    var triangles = TriangleMesh()
                    for polygon in try EnvelopeOpeningCuts.polygons(face:face,openings:floor.inclinedOpenings ?? []) where polygon.count >= 3 {
                        let points = polygon.map { SIMD3<Float>(Float($0.x),Float($0.y+(floor.elevation ?? 0)),Float($0.z)) }
                        for i in 1..<(points.count-1) { triangles.addTriangle(points[0],points[i],points[i+1]) }
                    }
                    let child = SCNNode();child.name = name("face_"+face.id.uuidString)
                    if !triangles.isEmpty { child.geometry = try geometry(triangles,ranges:[triangles.triangles.indices]) }
                    parent.addChildNode(child)
                }
                for opening in floor.inclinedOpenings ?? [] where opening.confirmed {
                    let points = opening.corners.map { SCNVector3(Float($0.x),Float($0.y+(floor.elevation ?? 0)),Float($0.z)) }
                    // SceneKit's native USD writer drops line primitives. An
                    // observed window pane preserves all four reveal corners
                    // without inventing reveal depth or widening the opening.
                    let face = ArchitecturalEnvelope.Face(id:opening.id,kind:opening.isDoor ? .door : .window,vertices:opening.corners,inferred:false)
                    guard let projection = EnvelopeFaceProjection(face) else { throw Failure.invalidMesh }
                    let triangulation = Polygon2D.triangulation(opening.corners.map(projection.project))
                    guard triangulation.complete else { throw Failure.invalidMesh }
                    let indices:[UInt32] = triangulation.triangles.flatMap { [UInt32($0.0),UInt32($0.1),UInt32($0.2)] }
                    let element = SCNGeometryElement(data:indices.withUnsafeBytes { Data($0) },primitiveType:.triangles,primitiveCount:indices.count/3,bytesPerIndex:4)
                    let child = SCNNode(geometry:SCNGeometry(sources:[SCNGeometrySource(vertices:points)],elements:[element]))
                    child.name = name((opening.isDoor ? "polygon_door_" : "roof_window_")+opening.id.uuidString);parent.addChildNode(child)
                }
                node.addChildNode(parent)
            }
            scene.rootNode.addChildNode(node)
        }
        return scene
    }
    /// Compact only referenced vertices; preserve winding and flat normals.
    static func geometry(_ mesh:TriangleMesh,ranges:[Range<Int>]) throws -> SCNGeometry {
        guard mesh.normals.count == mesh.positions.count,!ranges.isEmpty else { throw Failure.invalidMesh }
        var remap:[UInt32:UInt32] = [:],vertices:[SCNVector3] = [],normals:[SCNVector3] = [],indices:[UInt32] = []
        for range in ranges {
            guard !range.isEmpty,range.lowerBound >= 0,range.upperBound <= mesh.triangles.count else { throw Failure.invalidMesh }
            for triangle in mesh.triangles[range] { for old in [triangle.x,triangle.y,triangle.z] {
                guard Int(old) < mesh.positions.count else { throw Failure.invalidMesh }
                if remap[old] == nil {
                    let p = mesh.positions[Int(old)],n = mesh.normals[Int(old)]
                    guard [p.x,p.y,p.z,n.x,n.y,n.z].allSatisfy(\.isFinite) else { throw Failure.invalidMesh }
                    remap[old] = UInt32(vertices.count)
                    vertices.append(SCNVector3(p.x,p.y,p.z));normals.append(SCNVector3(n.x,n.y,n.z))
                }
                indices.append(remap[old]!)
            } }
        }
        let element = SCNGeometryElement(data:indices.withUnsafeBytes { Data($0) },primitiveType:.triangles,primitiveCount:indices.count/3,bytesPerIndex:4)
        return SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),SCNGeometrySource(normals:normals)],elements:[element])
    }
}
