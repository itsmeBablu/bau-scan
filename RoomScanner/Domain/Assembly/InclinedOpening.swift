import Foundation
import simd

/// Ordered observed opening boundary, expressed in the envelope frame.
/// Legacy records remain rectangles unless polygonal is explicitly true.
struct InclinedOpening:Codable,Equatable,Identifiable {
    enum Failure:Error { case incomplete, nonPlanar, invalidRectangle, invalidHost }
    var id:UUID
    var hostFaceID:UUID
    var corners:[TechnicalPoint3]
    var confirmed:Bool
    var polygonal:Bool? = nil
    var elementKind:Opening.Kind? = nil
    var isDoor:Bool { elementKind == .door }
    struct Measurement:Equatable {
        var width:Double
        var height:Double
        var projectedBoundary:[Point2D]
        var usesBoundingSpans = false
    }
    func measure(host:ArchitecturalEnvelope.Face,tolerance:Double = 0.02) throws -> Measurement {
        guard tolerance.isFinite,tolerance > 0,tolerance <= 0.05,elementKind != .opening,
              (polygonal == true ? (3...128).contains(corners.count) : corners.count == 4),corners.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else { throw Failure.incomplete }
        guard host.id == hostFaceID,[.slope,.ceiling,.wall].contains(host.kind),!host.inferred,host.vector.count >= 3 else { throw Failure.invalidHost }
        guard !isDoor || (host.kind == .wall && (host.slopeFromHorizontal ?? 0) >= 85) else { throw Failure.invalidHost }
        let p = corners.map { SIMD3($0.x,$0.y,$0.z) },h = host.vector
        var cross = SIMD3<Double>.zero
        for i in h.indices { cross += simd_cross(h[i],h[(i+1)%h.count]) }
        guard simd_length(cross) > 1e-8 else { throw Failure.invalidHost }
        let normal = simd_normalize(cross)
        guard p.allSatisfy({ abs(simd_dot($0-h[0],normal)) <= tolerance }) else { throw Failure.nonPlanar }
        let u = simd_normalize(h[1]-h[0]),v = simd_normalize(simd_cross(normal,u))
        func project(_ point:SIMD3<Double>) -> Point2D { let d = point-h[0];return .init(x:simd_dot(d,u),y:simd_dot(d,v)) }
        let polygon = h.map(project)
        guard PolygonFootprintContainment.contains(p.map(project),in:polygon) else { throw Failure.invalidHost }
        if polygonal == true {
            let face = ArchitecturalEnvelope.Face(id:id,kind:isDoor ? .door : .window,vertices:corners,inferred:false)
            guard ArchitecturalEnvelope.validPolygon(face),let projection = EnvelopeFaceProjection(face) else { throw Failure.invalidRectangle }
            // Width follows the horizontal direction of a wall/slope; height
            // follows the upward direction in that plane, independent of which
            // observed corner happens to be first in the mesh boundary.
            let horizontal = simd_cross(SIMD3<Double>(0,1,0),normal)
            let flat:[Point2D]
            if simd_length(horizontal) > 1e-8 {
                let a = simd_normalize(horizontal),b = simd_normalize(simd_cross(normal,a))
                flat = p.map { point in let d = point-p[0];return .init(x:simd_dot(d,a),y:simd_dot(d,b)) }
            } else { flat = corners.map(projection.project) }
            let bounds = Rect2D.bounding(flat)
            guard bounds.width > 0.05,bounds.height > 0.05 else { throw Failure.invalidRectangle }
            return .init(width:bounds.width,height:bounds.height,projectedBoundary:corners.map { .init(x:$0.x,y:-$0.z) },usesBoundingSpans:true)
        }
        let edges = p.indices.map { p[($0+1)%4]-p[$0] },lengths = edges.map(simd_length)
        guard lengths.allSatisfy({ $0 > 0.05 }),abs(lengths[0]-lengths[2]) <= tolerance,abs(lengths[1]-lengths[3]) <= tolerance,
              abs(simd_dot(simd_normalize(edges[0]),simd_normalize(edges[1]))) < 0.05 else { throw Failure.invalidRectangle }
        return .init(width:(lengths[0]+lengths[2])/2,height:(lengths[1]+lengths[3])/2,projectedBoundary:corners.map { .init(x:$0.x,y:-$0.z) })
    }
}

extension InclinedOpening {
    /// A classified window polygon is an observation, not a confirmed hole.
    /// Require exactly one observed inclined host and a valid in-plane rectangle.
    static func proposals(observations:[ArchitecturalEnvelope.Face],envelope:ArchitecturalEnvelope,includeVerticalHosts:Bool = false) -> [InclinedOpening] {
        guard observations.count <= 1000,envelope.faces.count <= 2000 else { return [] }
        var result:[InclinedOpening] = []
        for observation in observations where [.window,.door].contains(observation.kind) && !observation.inferred {
            var corners = observation.vertices
            guard corners.count <= 128 else { continue }
            // Remove redundant collinear mesh boundary vertices without fitting
            // a rectangle or extending beyond the observed window polygon.
            var changed = true
            while corners.count > 4 && changed {
                changed = false
                for i in corners.indices {
                    let a = corners[(i+corners.count-1)%corners.count],b = corners[i],c = corners[(i+1)%corners.count]
                    let u = SIMD3(b.x-a.x,b.y-a.y,b.z-a.z),v = SIMD3(c.x-b.x,c.y-b.y,c.z-b.z)
                    if simd_length(u) > 1e-6,simd_length(v) > 1e-6,simd_dot(simd_normalize(u),simd_normalize(v)) > 0.9999 {
                        corners.remove(at:i);changed = true;break
                    }
                }
            }
            guard (3...128).contains(corners.count) else { continue }
            let kind:Opening.Kind? = observation.kind == .door ? .door : nil
            let hosts = envelope.faces.filter { host in
                guard !host.inferred,let angle = host.slopeFromHorizontal,
                      (host.kind == .slope && (5...85).contains(angle)) || (includeVerticalHosts && host.kind == .wall && angle >= 85) else { return false }
                let rectangular = InclinedOpening(id:observation.id,hostFaceID:host.id,corners:corners,confirmed:false,elementKind:kind)
                let polygon = InclinedOpening(id:observation.id,hostFaceID:host.id,corners:corners,confirmed:false,polygonal:true,elementKind:kind)
                return (try? rectangular.measure(host:host)) != nil || (try? polygon.measure(host:host)) != nil
            }
            guard hosts.count == 1,let host = hosts.first else { continue }
            var opening = InclinedOpening(id:observation.id,hostFaceID:host.id,corners:corners,confirmed:false,elementKind:kind)
            if (try? opening.measure(host:host)) == nil { opening.polygonal = true }
            result.append(opening)
        }
        return result
    }
}
