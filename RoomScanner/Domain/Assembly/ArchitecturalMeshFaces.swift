import Foundation
import simd

/// Connected coplanar architectural mesh triangles become editable boundary
/// polygons. Unknown/furniture classifications never silently become ceilings.
enum ArchitecturalMeshFaces {
    struct Proposal { var faces:[ArchitecturalEnvelope.Face];var rejectedComponents:Int }
    static func extract(_ snapshot:TechnicalMeshSnapshot,minimumArea:Double = 0.1,includeOpenings:Bool = false) -> Proposal {
        var faces:[ArchitecturalEnvelope.Face] = [],rejected = 0
        for patch in snapshot.patches {
            guard let classes = patch.faceClasses,patch.triangleIndices.count%3 == 0,classes.count == patch.triangleIndices.count/3,
                  patch.triangleIndices.count <= 600_000,patch.triangleIndices.allSatisfy({ Int($0) < patch.vertices.count }) else { rejected += 1;continue }
            let vertices = patch.vertices.map { SIMD3($0.x,$0.y,$0.z) }
            var triangles:[Int:[Int]] = [:],normals:[Int:SIMD3<Double>] = [:],edges:[String:[Int]] = [:]
            func edge(_ a:Int,_ b:Int) -> String { "\(min(a,b)):\(max(a,b))" }
            for i in classes.indices where ([UInt8(1),2,3]+(includeOpenings ? [6,7] : [])).contains(classes[i]) {
                let ids = (0..<3).map { Int(patch.triangleIndices[i*3+$0]) }
                let n = simd_cross(vertices[ids[1]]-vertices[ids[0]],vertices[ids[2]]-vertices[ids[0]])
                guard simd_length(n) > 1e-8 else { continue }
                triangles[i] = ids;normals[i] = simd_normalize(n)
                for j in 0..<3 { edges[edge(ids[j],ids[(j+1)%3]),default:[]].append(i) }
            }
            var visited = Set<Int>()
            for seed in triangles.keys.sorted() where !visited.contains(seed) {
                guard let normal = normals[seed],let first = triangles[seed]?.first else { continue }
                var queue = [seed],component:[Int] = [];visited.insert(seed)
                while let current = queue.popLast() {
                    component.append(current)
                    guard let ids = triangles[current] else { continue }
                    for j in 0..<3 { for neighbor in edges[edge(ids[j],ids[(j+1)%3])] ?? [] where !visited.contains(neighbor) {
                        guard classes[neighbor] == classes[seed],let other = normals[neighbor],abs(simd_dot(normal,other)) > cos(3 * .pi/180),let points = triangles[neighbor],points.allSatisfy({ abs(simd_dot(vertices[$0]-vertices[first],normal)) <= 0.02 }) else { continue }
                        visited.insert(neighbor);queue.append(neighbor)
                    } }
                }
                var counts:[String:Int] = [:],directed:[(Int,Int)] = []
                for t in component { guard let ids = triangles[t] else { continue };for j in 0..<3 { let a=ids[j],b=ids[(j+1)%3];counts[edge(a,b),default:0] += 1;directed.append((a,b)) } }
                var boundary = directed.filter { counts[edge($0.0,$0.1)] == 1 }
                guard let initial = boundary.first else { rejected += 1;continue }
                var loop = [initial.0],next = initial.1;boundary.removeFirst()
                while next != loop[0],loop.count <= directed.count {
                    loop.append(next)
                    guard let index = boundary.firstIndex(where:{ $0.0 == next }) else { break }
                    next = boundary.remove(at:index).1
                }
                guard next == loop[0],boundary.isEmpty,loop.count >= 3 else { rejected += 1;continue }
                let kind:ArchitecturalEnvelope.Face.Kind = classes[seed] == 6 ? .window : classes[seed] == 7 ? .door : classes[seed] == 2 ? .floor : abs(normal.y) < 0.15 ? .wall : abs(normal.y) > 0.98 ? .ceiling : .slope
                var bytes = withUnsafeBytes(of:patch.anchorID.uuid) { Array($0) }
                for i in 0..<4 { bytes[12+i] ^= UInt8(truncatingIfNeeded:seed >> (i*8)) }
                let identity = UUID(uuid:(bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
                let observed = loop.map { patch.vertices[$0] }
                var face = ArchitecturalEnvelope.Face(id:identity,kind:kind,vertices:observed,inferred:false)
                if !ArchitecturalEnvelope.validPolygon(face) {
                    let indices = Set(component.flatMap { triangles[$0] ?? [] }).sorted()
                    let step = max(1,(indices.count+511)/512)
                    let sample = stride(from:0,to:indices.count,by:step).map { patch.vertices[indices[$0]] }
                    guard let fit = ObservedPlaneFit.fit(sample),
                          indices.allSatisfy({ abs(fit.signedDistance(patch.vertices[$0])) <= 0.03 }) else { rejected += 1;continue }
                    face.vertices = observed.map(fit.project);face.originalVertices = observed
                    guard ArchitecturalEnvelope.validPolygon(face) else { rejected += 1;continue }
                }
                if face.area >= minimumArea { faces.append(face) } else { rejected += 1 }
            }
        }
        return Proposal(faces:ObservedEnvelopeSeams.reconcile(stitch(faces)),rejectedComponents:rejected)
    }
}


extension ArchitecturalMeshFaces {
    /// Join only touching coplanar observed patches. No convex hull, gap filling,
    /// or inferred ceiling is used. Branches/holes retain the separate patches.
    static func stitch(_ input:[ArchitecturalEnvelope.Face]) -> [ArchitecturalEnvelope.Face] {
        guard input.count <= 512 else { return input }
        var faces = input.sorted { $0.id.uuidString < $1.id.uuidString }
        var changed = true
        while changed {
            changed = false
            outer: for i in faces.indices { for j in faces.indices where j > i {
                if let joined = joined(faces[i],faces[j]) {
                    faces[i] = joined;faces.remove(at:j);changed = true;break outer
                }
            } }
        }
        return faces
    }
    private static func joined(_ a:ArchitecturalEnvelope.Face,_ b:ArchitecturalEnvelope.Face) -> ArchitecturalEnvelope.Face? {
        let epsilon = 0.00001
        guard a.kind == b.kind,!a.inferred,!b.inferred,a.vertices.count <= 128,b.vertices.count <= 128,
              a.originalVertices == nil,b.originalVertices == nil else { return nil }
        let p = a.vector,q = b.vector
        guard let p0 = p.first,let q0 = q.first else { return nil }
        let minA = p.reduce(p0,simd_min),maxA = p.reduce(p0,simd_max),minB = q.reduce(q0,simd_min),maxB = q.reduce(q0,simd_max)
        guard minA.x <= maxB.x+epsilon,minB.x <= maxA.x+epsilon,
              minA.y <= maxB.y+epsilon,minB.y <= maxA.y+epsilon,
              minA.z <= maxB.z+epsilon,minB.z <= maxA.z+epsilon,
              ArchitecturalEnvelope.validPolygon(a),ArchitecturalEnvelope.validPolygon(b) else { return nil }
        func normal(_ points:[SIMD3<Double>]) -> SIMD3<Double> {
            var n = SIMD3<Double>.zero
            for i in points.indices { n += simd_cross(points[i],points[(i+1)%points.count]) }
            return simd_normalize(n)
        }
        let n = normal(p),m = normal(q)
        guard abs(simd_dot(n,m)) > 0.99999,q.allSatisfy({abs(simd_dot($0-p[0],n)) <= epsilon}) else { return nil }
        var vertices = a.vertices
        func index(_ point:TechnicalPoint3) -> Int {
            if let i = vertices.firstIndex(where:{$0.distance(to:point) <= epsilon}) { return i }
            vertices.append(point);return vertices.count-1
        }
        let left = a.vertices.map(index),right = (simd_dot(n,m) > 0 ? b.vertices : Array(b.vertices.reversed())).map(index)
        var edges:[(Int,Int)] = []
        for polygon in [left,right] {
            for i in polygon.indices {
                let from = polygon[i],to = polygon[(i+1)%polygon.count]
                let x = vertices[from],y = vertices[to],u = SIMD3(y.x-x.x,y.y-x.y,y.z-x.z),length = simd_length(u)
                guard length > epsilon else { return nil }
                var stops:[(Int,Double)] = []
                for k in vertices.indices {
                    let v = SIMD3(vertices[k].x-x.x,vertices[k].y-x.y,vertices[k].z-x.z)
                    let t = simd_dot(v,u)/(length*length)
                    if t >= -1e-8,t <= 1+1e-8,simd_length(v-u*t) <= epsilon { stops.append((k,t)) }
                }
                stops.sort { $0.1 < $1.1 }
                for pair in zip(stops,stops.dropFirst()) { edges.append((pair.0.0,pair.1.0)) }
            }
        }
        var boundary:[(Int,Int)] = [],cancelled = 0
        for edge in edges {
            if let i = boundary.firstIndex(where:{$0.0 == edge.1 && $0.1 == edge.0}) { boundary.remove(at:i);cancelled += 1 }
            else { boundary.append(edge) }
        }
        guard cancelled > 0,boundary.count >= 3,let first = boundary.first else { return nil }
        var loop = [first.0],next = first.1;boundary.removeFirst()
        while next != loop[0] {
            guard loop.count <= 256,!loop.contains(next) else { return nil }
            loop.append(next)
            let matches = boundary.indices.filter { boundary[$0].0 == next }
            guard matches.count == 1,let i = matches.first else { return nil }
            next = boundary.remove(at:i).1
        }
        guard boundary.isEmpty else { return nil }
        var result = a;result.vertices = loop.map { vertices[$0] }
        result.sourceFaceIDs = Array(Set((a.sourceFaceIDs ?? [a.id])+(b.sourceFaceIDs ?? [b.id]))).sorted { $0.uuidString < $1.uuidString }
        guard ArchitecturalEnvelope.validPolygon(result),abs(result.area-a.area-b.area) <= max(epsilon,(a.area+b.area)*1e-6) else { return nil }
        return result
    }
}
