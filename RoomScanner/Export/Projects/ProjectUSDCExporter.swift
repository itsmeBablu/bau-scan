import Foundation
import SceneKit
import simd

/// Direct native USD hierarchy; no lossy OBJ / material-subset bridge.
enum ProjectUSDCExporter {
    enum Failure:Error { case invalidOutput, invalidMesh }
    static func name(_ value:String) -> String {
        value.replacingOccurrences(of:"-",with:"_").replacingOccurrences(of:"+",with:"_plus_")
    }
    static func write(_ revision:ProjectLayoutRevision,to destination:URL) throws {
        let scene = try makeScene(revision)
        guard scene.write(to:destination,options:nil,delegate:nil,progressHandler:nil) else { throw Failure.invalidOutput }
        let handle = try FileHandle(forReadingFrom:destination);defer { try? handle.close() }
        let header = try handle.read(upToCount:8) ?? Data()
        guard destination.pathExtension.lowercased() == "usdz" ? header.starts(with:[0x50,0x4b,0x03,0x04]) : header == Data("PXR-USDC".utf8) else { throw Failure.invalidOutput }
    }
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
                    let indices:[UInt32] = [0,1,1,2,2,3,3,0]
                    let element = SCNGeometryElement(data:indices.withUnsafeBytes { Data($0) },primitiveType:.line,primitiveCount:4,bytesPerIndex:4)
                    let child = SCNNode(geometry:SCNGeometry(sources:[SCNGeometrySource(vertices:points)],elements:[element]))
                    child.name = name("roof_window_"+opening.id.uuidString);parent.addChildNode(child)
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
