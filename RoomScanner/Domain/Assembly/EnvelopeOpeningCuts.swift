import Foundation
import simd

enum EnvelopeOpeningCuts {
    static func polygons(face:ArchitecturalEnvelope.Face,openings:[InclinedOpening]) throws -> [[TechnicalPoint3]] {
        let points = face.vector
        guard points.count >= 3 else { return [] }
        let origin = points[0],u = simd_normalize(points[1]-origin)
        var normal = SIMD3<Double>.zero
        for i in points.indices { normal += simd_cross(points[i],points[(i+1)%points.count]) }
        guard simd_length(normal) > 1e-8 else { return [] }
        let v = simd_normalize(simd_cross(simd_normalize(normal),u))
        func project(_ p:SIMD3<Double>) -> Point2D { let d=p-origin;return .init(x:simd_dot(d,u),y:simd_dot(d,v)) }
        let flat = points.map(project)
        let triangulation = Polygon2D.triangulation(flat)
        guard triangulation.complete else { throw CocoaError(.fileReadCorruptFile) }
        var pieces = triangulation.triangles.map { [flat[$0.0],flat[$0.1],flat[$0.2]] }
        for opening in openings where opening.confirmed && opening.hostFaceID == face.id {
            _ = try opening.measure(host:face)
            var hole = opening.corners.map { project(SIMD3($0.x,$0.y,$0.z)) }
            if Polygon2D.signedArea(hole) < 0 { hole.reverse() }
            let triangulation = Polygon2D.triangulation(hole)
            guard triangulation.complete else { throw CocoaError(.fileReadCorruptFile) }
            let cutters = opening.polygonal == true ? triangulation.triangles.map { [hole[$0.0],hole[$0.1],hole[$0.2]] } : [hole]
            for cutter in cutters {
              pieces = pieces.flatMap { polygon in
                var inside = polygon,outside:[[Point2D]] = []
                for i in cutter.indices {
                    let a = cutter[i],b = cutter[(i+1)%cutter.count]
                    let rejected = clip(inside,a:a,b:b,positive:false)
                    if rejected.count >= 3,Polygon2D.area(rejected) > 1e-10 { outside.append(rejected) }
                    inside = clip(inside,a:a,b:b,positive:true)
                    if inside.isEmpty { break }
                }
                return outside
              }
            }
        }
        return pieces.map { polygon in polygon.map { p in let point = origin+u*p.x+v*p.y;return .init(x:point.x,y:point.y,z:point.z) } }
    }
    private static func clip(_ polygon:[Point2D],a:Point2D,b:Point2D,positive:Bool) -> [Point2D] {
        guard !polygon.isEmpty else { return [] }
        let d = b-a
        func side(_ p:Point2D) -> Double { let delta = p-a;return (d.x*delta.y-d.y*delta.x)*(positive ? 1 : -1) }
        var result:[Point2D] = []
        for i in polygon.indices {
            let start=polygon[i],end=polygon[(i+1)%polygon.count],s=side(start),e=side(end)
            if s >= 0 { result.append(start) }
            if (s >= 0) != (e >= 0),abs(s-e) > 1e-12 { result.append(start+(end-start)*(s/(s-e))) }
        }
        return result
    }
}
