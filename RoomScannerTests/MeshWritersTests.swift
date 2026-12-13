import XCTest
@testable import RoomScanner

final class MeshWritersTests: XCTestCase {
    func testPLYCacheSaturationRetainsUncachedValuesAndSignedZero() {
        var m = TriangleMesh()
        for i in 0..<5000 {
            let value = Float(i)*0.125
            m.positions.append(.init(value,-value,Float(i%7)*0.03125))
            m.normals.append(.init(-Float.zero,Float.zero,1))
        }
        let output = String(decoding:MeshWriters.ply(m,name:"Distinct values"),as:UTF8.self)
        let rows = output.components(separatedBy:"end_header\n")[1].split(separator:"\n")
        XCTAssertEqual(rows.count,5000)
        for i in [0,1,2048,4095,4096,4999] {
            let p = m.positions[i]
            let expected = [p.x,p.y,p.z].map { v in
                String(format:"%.4f",locale:Locale(identifier:"en_US_POSIX"),v == 0 ? Double.zero : Double(v))
            }.joined(separator:" ")+" 0.0000 0.0000 1.0000"
            XCTAssertEqual(String(rows[i]),expected)
        }
        XCTAssertEqual(output,String(decoding:MeshWriters.ply(m,name:"Distinct values"),as:UTF8.self))
        let obj = String(decoding:MeshWriters.obj(m,name:"Distinct values"),as:UTF8.self)
        let vertexRows = obj.split(separator:"\n").filter {$0.hasPrefix("v ")}
        let normalRows = obj.split(separator:"\n").filter {$0.hasPrefix("vn ")}
        XCTAssertEqual(vertexRows.count,5000);XCTAssertEqual(normalRows.count,5000)
        for i in [0,1,2048,4095,4096,4999] {
            let values = rows[i].split(separator:" ").prefix(3).joined(separator:" ")
            XCTAssertEqual(String(vertexRows[i]),"v "+values)
            XCTAssertEqual(String(normalRows[i]),"vn 0.0000 0.0000 1.0000")
        }
    }
    func testPLYVertexBytesMatchUncachedFormatting() {
        let m = SyntheticWorkload.largeMesh(triangles:2000)
        let output = String(decoding:MeshWriters.ply(m,name:"Cache equivalence"),as:UTF8.self)
        let body = output.components(separatedBy:"end_header\n")[1].split(separator:"\n")
        XCTAssertEqual(body.count,m.positions.count+m.triangles.count)
        for (index,pair) in zip(m.positions,m.normals).enumerated() {
            let (p,n) = pair
            let expected = [p.x,p.y,p.z,n.x,n.y,n.z].map { value in
                String(format:"%.4f",locale:Locale(identifier:"en_US_POSIX"),value == 0 ? Double.zero : Double(value))
            }.joined(separator:" ")
            XCTAssertEqual(String(body[index]),expected)
        }
    }
    private var mesh: TriangleMesh { PlanMeshBuilder().build(House(room: FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon"))) }

    func testOBJ() {
        let m = mesh
        let s = String(decoding: MeshWriters.obj(m, name: "Salon test"), as: UTF8.self)
        let lines = s.split(separator: "\n")
        XCTAssertEqual(lines.filter { $0.hasPrefix("v ") }.count, m.positions.count)
        XCTAssertEqual(lines.filter { $0.hasPrefix("vn ") }.count, m.normals.count)
        XCTAssertEqual(lines.filter { $0.hasPrefix("f ") }.count, m.triangles.count)
        XCTAssertEqual(lines.filter { $0.hasPrefix("g ") }.map { String($0.dropFirst(2)) }, ["walls", "doors", "windows", "floor", "objects"])
        XCTAssertTrue(s.contains("o Salon_test"))
        let vertices = lines.filter {$0.hasPrefix("v ")}
        let normals = lines.filter {$0.hasPrefix("vn ")}
        for (index,p) in m.positions.enumerated() {
            let expected = [p.x,p.y,p.z].map {String(format:"%.4f",locale:Locale(identifier:"en_US_POSIX"),$0 == 0 ? Double.zero : Double($0))}.joined(separator:" ")
            XCTAssertEqual(String(vertices[index]),"v "+expected)
        }
        for (index,n) in m.normals.enumerated() {
            let expected = [n.x,n.y,n.z].map {String(format:"%.4f",locale:Locale(identifier:"en_US_POSIX"),$0 == 0 ? Double.zero : Double($0))}.joined(separator:" ")
            XCTAssertEqual(String(normals[index]),"vn "+expected)
        }
        // 1-based indices within bounds.
        let maxIndex = lines.filter { $0.hasPrefix("f ") }.flatMap { $0.split(separator: " ").dropFirst().compactMap { Int($0.split(separator: "/")[0]) } }.max()
        XCTAssertEqual(maxIndex, m.positions.count)
        XCTAssertFalse(lines.contains { ($0.hasPrefix("v ") || $0.hasPrefix("vn ")) && $0.contains(",") }, "décimales avec virgule")
    }

    func testSTLBinaryLayout() {
        let m = mesh
        let d = MeshWriters.stl(m, name: "Salon")
        XCTAssertEqual(d.count, 84 + 50 * m.triangles.count)
        let count = d.subdata(in: 80..<84).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        XCTAssertEqual(Int(UInt32(littleEndian: count)), m.triangles.count)
        XCTAssertTrue(String(decoding: d.prefix(9), as: UTF8.self).hasPrefix("dWalkScan"))
    }

    func testPLYHeader() {
        let m = mesh
        let s = String(decoding: MeshWriters.ply(m, name: "Salon"), as: UTF8.self)
        XCTAssertTrue(s.hasPrefix("ply\nformat ascii 1.0\n"))
        XCTAssertTrue(s.contains("element vertex \(m.positions.count)\n"))
        XCTAssertTrue(s.contains("element face \(m.triangles.count)\n"))
        let body = s.components(separatedBy: "end_header\n")[1].split(separator: "\n")
        XCTAssertEqual(body.count, m.positions.count + m.triangles.count)
        XCTAssertTrue(body.suffix(m.triangles.count).allSatisfy { $0.hasPrefix("3 ") })
    }
}
