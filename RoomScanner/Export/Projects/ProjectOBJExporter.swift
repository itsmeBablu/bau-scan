import Foundation

/// One accepted floor model: resolved room solids plus observed architectural
/// envelope faces. Raw scan meshes remain a separate optional evidence delivery.
enum ProjectOBJExporter {
    /// One building model with stable floor/element groups and elevations once.
    static func data(_ revision:ProjectLayoutRevision,projectName:String) throws -> Data {
        try revision.validate()
        var result = Data("# dWalkScan accepted building revision \(revision.revision)\n# units: metres; Y up\n".utf8)
        var vertices = 0,normals = 0
        for floor in revision.floors.sorted(by:{$0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order}) {
            let bytes = try data(floor,projectName:projectName)
            var localVertices = 0,localNormals = 0
            for line in String(decoding:bytes,as:UTF8.self).split(separator:"\n") {
                var output = String(line)
                if line.hasPrefix("v ") { localVertices += 1 }
                else if line.hasPrefix("vn ") { localNormals += 1 }
                else if line.hasPrefix("f ") || line.hasPrefix("l ") {
                    let parts = line.split(separator:" ")
                    let shifted = try parts.dropFirst().map { token -> String in
                        let fields = token.split(separator:"/",omittingEmptySubsequences:false)
                        guard let index = Int(fields[0]),index > 0,index <= localVertices,fields.count == 1 || (fields.count == 3 && fields[1].isEmpty) else { throw CocoaError(.fileReadCorruptFile) }
                        if fields.count == 1 { return String(vertices+index) }
                        guard let normal = Int(fields[2]),normal > 0,normal <= localNormals else { throw CocoaError(.fileReadCorruptFile) }
                        return "\(vertices+index)//\(normals+normal)"
                    }
                    output = String(parts[0])+" "+shifted.joined(separator:" ")
                }
                result.append(Data((output+"\n").utf8))
            }
            vertices += localVertices;normals += localNormals
        }
        return result
    }
    static func data(_ floor:ProjectLayoutRevision.Floor,projectName:String) throws -> Data {
        guard floor.elevation?.isFinite ?? true else { throw CocoaError(.fileReadCorruptFile) }
        var mesh = ProjectArchitecturalMesh.build(floor)
        if let elevation = floor.elevation {
            for i in mesh.positions.indices { mesh.positions[i].y += Float(elevation) }
        }
        var result = MeshWriters.obj(mesh,name:projectName+" — "+floor.name)
        guard let envelope = floor.envelope else { return result }
        // EnvelopeOBJWriter has local, positive vertex indices. Its faces omit
        // normals, so only vertex indices need offsetting after the room mesh.
        let appended = try EnvelopeOBJWriter.data(envelope,openings:floor.inclinedOpenings ?? [],elevation:floor.elevation ?? 0)
        let prefix = "floor_"+floor.id.uuidString+"_"+ArchivePath.component(floor.name)+"/interior_envelope/"
        var lines:[String] = [],count = 0
        for line in String(decoding:appended,as:UTF8.self).split(separator:"\n") {
            if line.hasPrefix("v ") { count += 1;lines.append(String(line)) }
            else if line.hasPrefix("g ") { lines.append("g "+prefix+String(line.dropFirst(2))) }
            else if line.hasPrefix("f ") || line.hasPrefix("l ") {
                let parts = line.split(separator:" ")
                let indices = try parts.dropFirst().map { part -> String in
                    guard let index = Int(part),index > 0,index <= count else { throw CocoaError(.fileReadCorruptFile) }
                    return String(mesh.positions.count+index)
                }
                lines.append(String(parts[0])+" "+indices.joined(separator:" "))
            } else if line.hasPrefix("#") { lines.append(String(line)) }
            else { throw CocoaError(.fileReadCorruptFile) }
        }
        result.append(Data((lines.joined(separator:"\n")+"\n").utf8))
        return result
    }
}
