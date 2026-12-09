import Foundation
import simd

/// Interior polygon faces in metres, with Y vertical. Winding must be consistent.
struct ArchitecturalEnvelope:Codable,Equatable {
    struct Face:Codable,Equatable,Identifiable {
        enum Kind:String,Codable { case floor,wall,ceiling,slope,overhead,stairVoid,window,door }
        var id:UUID
        var kind:Kind
        var vertices:[TechnicalPoint3]
        var inferred:Bool
        var originalVertices:[TechnicalPoint3]? = nil
        var sourceFaceIDs:[UUID]? = nil
        var vector:[SIMD3<Double>] { vertices.map { SIMD3($0.x,$0.y,$0.z) } }
        var area:Double {
            let p = vector
            guard p.count >= 3 else { return 0 }
            var normal = SIMD3<Double>.zero
            for i in p.indices { normal += simd_cross(p[i],p[(i+1)%p.count]) }
            return simd_length(normal)/2
        }
        var slopeFromHorizontal:Double? {
            let p = vector
            guard p.count >= 3 else { return nil }
            var n = SIMD3<Double>.zero
            for i in p.indices { n += simd_cross(p[i],p[(i+1)%p.count]) }
            guard simd_length(n) > 1e-8 else { return nil }
            return acos(min(1,abs(n.y)/simd_length(n)))*180 / .pi
        }
    }
    var faces:[Face]
    struct Analysis:Equatable {
        var volume:Double?
        var missingOrInferredBoundary:Bool
        var faceAreas:[UUID:Double]
    }
    func analyze(tolerance:Double = 0.001) -> Analysis {
        let envelope = faces.filter { ![.overhead,.stairVoid].contains($0.kind) }
        var volume = 0.0,edges:[String:Int] = [:],directions:[String:Int] = [:],areas:[UUID:Double] = [:]
        var invalid = envelope.isEmpty || !tolerance.isFinite || tolerance <= 0
        func key(_ p:SIMD3<Double>) -> String {
            [p.x,p.y,p.z].map { String(($0/max(tolerance,1e-6)).rounded()) }.joined(separator:",")
        }
        guard tolerance.isFinite,tolerance > 0,tolerance <= 0.05,
              envelope.count <= 2000,envelope.reduce(0,{$0+$1.vertices.count}) <= 10_000 else {
            return Analysis(volume:nil,missingOrInferredBoundary:true,faceAreas:[:])
        }
        var unique:[String:SIMD3<Double>] = [:]
        for point in envelope.flatMap(\.vector) where point.x.isFinite && point.y.isFinite && point.z.isFinite { unique[key(point)] = point }
        let vertices = unique.values.sorted { $0.x < $1.x }
        func firstX(_ x:Double) -> Int {
            var low = 0,high = vertices.count
            while low < high { let middle = (low+high)/2;if vertices[middle].x < x { low = middle+1 } else { high = middle } }
            return low
        }
        for face in envelope {
            let p = face.vector
            guard p.count >= 3,p.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else { invalid = true; continue }
            invalid = invalid || face.inferred || face.area < 1e-8
            var normal = SIMD3<Double>.zero
            for i in p.indices { normal += simd_cross(p[i],p[(i+1)%p.count]) }
            guard simd_length(normal) > 1e-8 else { invalid = true;continue }
            normal = simd_normalize(normal)
            if p.contains(where:{ abs(simd_dot($0-p[0],normal)) > max(tolerance,0.001) }) { invalid = true }
            let axis = simd_normalize(p[1]-p[0]),other = simd_cross(normal,axis)
            let flat = p.map { point -> Point2D in let delta = point-p[0];return .init(x:simd_dot(delta,axis),y:simd_dot(delta,other)) }
            let triangulation = Polygon2D.triangulation(flat)
            if !triangulation.complete { invalid = true }
            areas[face.id] = face.area
            for i in p.indices {
                let from = p[i],to = p[(i+1)%p.count],delta = to-from,lengthSquared = simd_length_squared(delta)
                guard lengthSquared > tolerance*tolerance else { invalid = true;continue }
                var stops:[(Double,String)] = [(0,key(from)),(1,key(to))]
                let start = firstX(min(from.x,to.x)-tolerance),end = firstX(max(from.x,to.x)+tolerance)
                for vertex in vertices[start..<end] {
                    let t = simd_dot(vertex-from,delta)/lengthSquared
                    guard t > 1e-8,t < 1-1e-8,simd_distance(vertex,from+delta*t) <= tolerance else { continue }
                    stops.append((t,key(vertex)))
                }
                stops.sort { $0.0 < $1.0 }
                var previous = stops[0].1
                for stop in stops.dropFirst() {
                    let a = previous,b = stop.1
                    guard a != b else { continue }
                    let edge = a < b ? a+"|"+b : b+"|"+a
                    edges[edge,default:0] += 1
                    directions[edge,default:0] += a < b ? 1 : -1
                    previous = b
                }
            }
            for triangle in triangulation.triangles { volume += simd_dot(p[triangle.0],simd_cross(p[triangle.1],p[triangle.2]))/6 }
        }
        invalid = invalid || edges.values.contains { $0 != 2 } || directions.values.contains { $0 != 0 }
        return Analysis(volume:invalid ? nil : abs(volume),missingOrInferredBoundary:invalid,faceAreas:areas)
    }
}

extension ArchitecturalEnvelope {
    struct JunctionMeasurement:Identifiable,Equatable {
        var id:String { firstFaceID.uuidString+"/"+secondFaceID.uuidString }
        var firstFaceID:UUID
        var secondFaceID:UUID
        var kind:String
        var interiorAngleDegrees:Double
        var heightAboveFloor:Double
    }
    /// Interior angles need a closed, consistently wound observed boundary.
    /// Reflex/concave junctions are withheld rather than reported as their acute
    /// complement. Heights use the observed horizontal floor datum, not world Y.
    func junctionMeasurements(tolerance:Double = 0.01) -> [JunctionMeasurement] {
        guard tolerance.isFinite,tolerance > 0,tolerance <= 0.05,!analyze().missingOrInferredBoundary else { return [] }
        let floors = faces.filter { $0.kind == .floor && ($0.slopeFromHorizontal ?? 90) < 1 }
        let levels = floors.flatMap(\.vertices).map(\.y)
        guard let low = levels.min(),let high = levels.max(),high-low <= tolerance else { return [] }
        let datum = (low+high)/2,allPoints = faces.flatMap(\.vector)
        func normal(_ face:Face) -> SIMD3<Double>? {
            let p = face.vector
            guard p.count >= 3 else { return nil }
            var n = SIMD3<Double>.zero
            for i in p.indices { n += simd_cross(p[i],p[(i+1)%p.count]) }
            guard simd_length(n) > 1e-8 else { return nil };n = simd_normalize(n)
            let distances = allPoints.map { simd_dot($0-p[0],n) }
            // Require a supporting plane; do not assume a concave corner is convex.
            if distances.allSatisfy({$0 <= tolerance}) { return n }
            if distances.allSatisfy({$0 >= -tolerance}) { return -n }
            return nil
        }
        var result:[JunctionMeasurement] = []
        for i in faces.indices { for j in faces.indices where j > i {
            let a = faces[i],b = faces[j]
            let wallSlope = (a.kind == .wall && b.kind == .slope) || (a.kind == .slope && b.kind == .wall)
            let ridge = a.kind == .slope && b.kind == .slope
            guard wallSlope || ridge,let n = normal(a),let m = normal(b) else { continue }
            for k in a.vertices.indices {
                let p = a.vertices[k],q = a.vertices[(k+1)%a.vertices.count]
                guard p.distance(to:q) > 0.1,abs(p.y-q.y) <= tolerance else { continue }
                let shared = b.vertices.indices.contains { t in
                    let u = b.vertices[t],v = b.vertices[(t+1)%b.vertices.count]
                    return (p.distance(to:u) <= tolerance && q.distance(to:v) <= tolerance) || (p.distance(to:v) <= tolerance && q.distance(to:u) <= tolerance)
                }
                guard shared else { continue }
                let angle = 180-acos(min(1,max(-1,simd_dot(n,m))))*180 / .pi
                result.append(.init(firstFaceID:a.id,secondFaceID:b.id,kind:ridge ? "Ridge" : "Wall-to-slope",interiorAngleDegrees:angle,heightAboveFloor:(p.y+q.y)/2-datum))
            }
        } }
        return result
    }
}


extension ArchitecturalEnvelope {
    enum EditFailure:Error { case invalidFace, invalidPolygon, openingConflict }
    /// A shared corner moves on every incident face. Original vertices are
    /// captured once, preserving the pre-edit reconstruction for later review.
    func replacing(faceID:UUID,vertices:[TechnicalPoint3],openings:[InclinedOpening]) throws -> ArchitecturalEnvelope {
        guard let index = faces.firstIndex(where:{$0.id == faceID}),vertices.count == faces[index].vertices.count,
              vertices.count >= 3,vertices.count <= 1000,
              vertices.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy({$0.isFinite && abs($0) < 100_000})}) else { throw EditFailure.invalidFace }
        let old = faces[index].vertices
        var result = self
        for i in result.faces.indices {
            let original = result.faces[i].vertices
            var updated = original
            for j in original.indices {
                let matches = old.indices.filter { original[j].distance(to:old[$0]) < 0.001 }
                guard matches.count <= 1 else { throw EditFailure.invalidPolygon }
                if let source = matches.first { updated[j] = vertices[source] }
            }
            guard updated != original else { continue }
            var face = result.faces[i];face.vertices = updated
            guard Self.validPolygon(face) else { throw EditFailure.invalidPolygon }
            face.originalVertices = face.originalVertices ?? original
            result.faces[i] = face
        }
        for opening in openings {
            guard let host = result.faces.first(where:{$0.id == opening.hostFaceID}), (try? opening.measure(host:host)) != nil else { throw EditFailure.openingConflict }
        }
        return result
    }
    static func validPolygon(_ face:Face) -> Bool {
        let p = face.vector
        guard p.count >= 3,face.area > 1e-8 else { return false }
        var normal = SIMD3<Double>.zero
        for i in p.indices { normal += simd_cross(p[i],p[(i+1)%p.count]) }
        guard simd_length(normal) > 1e-8 else { return false };normal = simd_normalize(normal)
        guard p.allSatisfy({abs(simd_dot($0-p[0],normal)) <= 0.001}),simd_length(p[1]-p[0]) > 1e-6 else { return false }
        let axis = simd_normalize(p[1]-p[0]),other = simd_cross(normal,axis)
        let flat = p.map { v -> Point2D in let d=v-p[0];return .init(x:simd_dot(d,axis),y:simd_dot(d,other)) }
        return Polygon2D.triangulation(flat).complete
    }
}
