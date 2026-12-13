import Foundation
import simd

/// Dependency-free mesh writers: OBJ (text, groups), STL (binary),
/// PLY (ASCII). Meters, Y up.
enum MeshWriters {
    private static let posix = Locale(identifier: "en_US_POSIX")
    private static func f(_ v: Float) -> String {
        let value:Double = v == 0 ? 0.0 : Double(v)
        return String(format:"%.4f",locale:posix,value)
    }

    /// Wavefront OBJ : `v`, `vn`, `g <groupe>`, faces `f v//vn`. Indices 1-based.
    static func obj(_ mesh: TriangleMesh, name: String) -> Data {
        var formatted:[UInt32:String] = [:]
        func number(_ value:Float) -> String {
            let key = value == 0 ? Float.zero.bitPattern : value.bitPattern
            if let cached = formatted[key] { return cached }
            let result = f(value)
            if formatted.count<4096 { formatted[key] = result }
            return result
        }
        var s = "# dWalkScan — \(name)\n# units: meters / y up\no \(name.replacingOccurrences(of: " ", with: "_"))\n"
        for p in mesh.positions { s += "v \(number(p.x)) \(number(p.y)) \(number(p.z))\n" }
        for n in mesh.normals { s += "vn \(number(n.x)) \(number(n.y)) \(number(n.z))\n" }
        var groups = mesh.groups
        if groups.isEmpty, !mesh.triangles.isEmpty { groups = [.init(name: "mesh", triangles: 0..<mesh.triangles.count)] }
        for g in groups {
            s += "g \(g.name.replacingOccurrences(of: " ", with: "_"))\n"
            for i in g.triangles {
                let t = mesh.triangles[i]
                s += "f \(t.x + 1)//\(t.x + 1) \(t.y + 1)//\(t.y + 1) \(t.z + 1)//\(t.z + 1)\n"
            }
        }
        return Data(s.utf8)
    }

    /// Binary STL: 80-byte header, UInt32 triangle count, 50 bytes per triangle (normal, 3 vertices, attribute).
    static func stl(_ mesh: TriangleMesh, name: String) -> Data {
        var d = Data()
        var header = Array("dWalkScan \(name)".utf8.prefix(80)); header += [UInt8](repeating: 0, count: 80 - header.count)
        d.append(contentsOf: header)
        d.append(le(UInt32(mesh.triangles.count)))
        for t in mesh.triangles {
            let a = mesh.positions[Int(t.x)], b = mesh.positions[Int(t.y)], c = mesh.positions[Int(t.z)]
            let n = simd_normalize(simd_cross(b - a, c - a))
            for v in [n, a, b, c] { d.append(le(v.x.bitPattern)); d.append(le(v.y.bitPattern)); d.append(le(v.z.bitPattern)) }
            d.append(le(UInt16(0)))
        }
        return d
    }

    /// PLY ASCII : `vertex` (x y z nx ny nz), `face` (liste d'indices).
    static func ply(_ mesh: TriangleMesh, name: String) -> Data {
        // Repeated coordinates and axis normals dominate scan meshes. Retain
        // exact formatted bytes within this export only; bound memory for
        // irregular clouds and never round keys or share mutable global state.
        var formatted:[UInt32:String] = [:]
        func number(_ value:Float) -> String {
            let key = value == 0 ? Float.zero.bitPattern : value.bitPattern
            if let cached = formatted[key] { return cached }
            let result = f(value)
            if formatted.count<4096 { formatted[key] = result }
            return result
        }
        var s = """
        ply
        format ascii 1.0
        comment dWalkScan — \(name) — meters, y up
        element vertex \(mesh.positions.count)
        property float x
        property float y
        property float z
        property float nx
        property float ny
        property float nz
        element face \(mesh.triangles.count)
        property list uchar int vertex_indices
        end_header

        """
        let comments = mesh.groups.map { group in
            "comment group \(group.name.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")) faces \(group.triangles.lowerBound) \(group.triangles.upperBound)\n"
        }.joined()
        s = s.replacingOccurrences(of: "end_header\n", with: comments + "end_header\n")
        for (p, n) in zip(mesh.positions, mesh.normals) { s += "\(number(p.x)) \(number(p.y)) \(number(p.z)) \(number(n.x)) \(number(n.y)) \(number(n.z))\n" }
        for t in mesh.triangles { s += "3 \(t.x) \(t.y) \(t.z)\n" }
        return Data(s.utf8)
    }

    private static func le<T: FixedWidthInteger>(_ v: T) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
}
