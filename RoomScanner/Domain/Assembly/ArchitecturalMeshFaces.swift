import Foundation
import simd

/// Connected coplanar architectural mesh triangles become editable boundary
/// polygons. Unknown/furniture classifications never silently become ceilings.
enum ArchitecturalMeshFaces {
    struct Proposal { var faces:[ArchitecturalEnvelope.Face];var rejectedComponents:Int }
    static func extract(_ snapshot:TechnicalMeshSnapshot,minimumArea:Double = 0.1,includeOpenings:Bool = false) -> Proposal {
        guard minimumArea.isFinite,minimumArea > 0 else { return .init(faces:[],rejectedComponents:snapshot.patches.count) }
        var faces:[ArchitecturalEnvelope.Face] = [],rejected = 0,smallCandidates = 0
        func threshold(_ kind:ArchitecturalEnvelope.Face.Kind) -> Double {
            [.window,.door].contains(kind) ? min(minimumArea,0.01) : minimumArea
        }
        for patch in snapshot.patches {
            guard let classes = patch.faceClasses,patch.triangleIndices.count%3 == 0,classes.count == patch.triangleIndices.count/3,
                  patch.vertices.count <= 250_000,patch.triangleIndices.count <= 600_000,
                  patch.triangleIndices.allSatisfy({ Int($0) < patch.vertices.count }),
                  patch.vertices.allSatisfy({ [$0.x,$0.y,$0.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) }) else { rejected += 1;continue }
            let vertices = patch.vertices.map { SIMD3($0.x,$0.y,$0.z) }
            // Some saved meshes repeat a vertex per triangle. Exact-coordinate
            // welding restores adjacency without snapping or moving evidence.
            var canonical:[SIMD3<Double>:Int] = [:]
            func vertexIndex(_ index:Int) -> Int {
                if let existing = canonical[vertices[index]] { return existing }
                canonical[vertices[index]] = index;return index
            }
            var triangles:[Int:[Int]] = [:],normals:[Int:SIMD3<Double>] = [:],edges:[String:[Int]] = [:]
            func edge(_ a:Int,_ b:Int) -> String { "\(min(a,b)):\(max(a,b))" }
            for i in classes.indices where ([UInt8(1),2,3]+(includeOpenings ? [6,7] : [])).contains(classes[i]) {
                let ids = (0..<3).map { vertexIndex(Int(patch.triangleIndices[i*3+$0])) }
                let n = simd_cross(vertices[ids[1]]-vertices[ids[0]],vertices[ids[2]]-vertices[ids[0]])
                guard simd_length(n) > 1e-8 else { continue }
                triangles[i] = ids;normals[i] = simd_normalize(n)
                for j in 0..<3 { edges[edge(ids[j],ids[(j+1)%3]),default:[]].append(i) }
            }
            var visited = Set<Int>()
            // Validate classified panes before using them to bridge a host. A
            // closed coplanar observed pane can complete a roof's window hole or
            // a wall's door notch; unknown/furniture gaps never do so.
            var openingOwner:[Int:Int] = [:],openingComponents:[Int:[Int]] = [:],openingIDs:[Int:UUID] = [:]
            let seeds = triangles.keys.sorted {
                let a = [UInt8(6),7].contains(classes[$0]) ? 0 : 1,b = [UInt8(6),7].contains(classes[$1]) ? 0 : 1
                return a == b ? $0 < $1 : a < b
            }
            for seed in seeds where !visited.contains(seed) {
                guard let normal = normals[seed],let first = triangles[seed]?.first else { continue }
                var queue = [seed],component:[Int] = [],local = Set([seed]),backing = Set<Int>();visited.insert(seed)
                while let current = queue.popLast() {
                    component.append(current)
                    guard let ids = triangles[current] else { continue }
                    for j in 0..<3 { for neighbor in edges[edge(ids[j],ids[(j+1)%3])] ?? [] {
                        if classes[neighbor] == classes[seed] {
                            guard !visited.contains(neighbor),let other = normals[neighbor],abs(simd_dot(normal,other)) > cos(3 * .pi/180),let points = triangles[neighbor],points.allSatisfy({ abs(simd_dot(vertices[$0]-vertices[first],normal)) <= 0.02 }) else { continue }
                            visited.insert(neighbor);if local.insert(neighbor).inserted { queue.append(neighbor) }
                        } else if includeOpenings,[UInt8(1),3].contains(classes[seed]),let owner = openingOwner[neighbor],!backing.contains(owner),let members = openingComponents[owner],members.count <= 20000 {
                            guard members.allSatisfy({ t in
                                guard let n = normals[t],let points = triangles[t] else { return false }
                                return abs(simd_dot(normal,n)) > cos(3 * .pi/180) && points.allSatisfy { abs(simd_dot(vertices[$0]-vertices[first],normal)) <= 0.02 }
                            }) else { continue }
                            // Conflicting wall/ceiling classifications around a
                            // pane need review rather than duplicate host faces.
                            let neighboringClasses = Set(members.flatMap { t -> [UInt8] in
                                guard let indices = triangles[t] else { return [] }
                                return (0..<3).flatMap { edges[edge(indices[$0],indices[($0+1)%3])] ?? [] }.compactMap { other in
                                    guard [UInt8(1),3].contains(classes[other]),let n = normals[other],abs(simd_dot(normal,n)) > cos(3 * .pi/180) else { return nil }
                                    return classes[other]
                                }
                            })
                            guard neighboringClasses == Set([classes[seed]]) else { continue }
                            backing.insert(owner)
                            for t in members where local.insert(t).inserted { queue.append(t) }
                        }
                    } }
                }
                var counts:[String:Int] = [:],directed:[(Int,Int)] = []
                for t in component { guard let ids = triangles[t] else { continue };for j in 0..<3 { let a=ids[j],b=ids[(j+1)%3];counts[edge(a,b),default:0] += 1;directed.append((a,b)) } }
                let boundary = directed.filter { counts[edge($0.0,$0.1)] == 1 }
                guard counts.values.allSatisfy({$0 == 1 || $0 == 2}),(3...1000).contains(boundary.count),let initial = boundary.first else { rejected += 1;continue }
                var outgoing:[Int:Int] = [:],incoming = Set<Int>(),branched = false
                for (a,b) in boundary {
                    if outgoing.updateValue(b,forKey:a) != nil || !incoming.insert(b).inserted { branched = true;break }
                }
                guard !branched else { rejected += 1;continue }
                var loop = [initial.0],next = initial.1,walked = Set([initial.0])
                while next != loop[0],loop.count <= boundary.count {
                    guard walked.insert(next).inserted,let following = outgoing[next] else { break }
                    loop.append(next);next = following
                }
                guard next == loop[0],loop.count == boundary.count else { rejected += 1;continue }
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
                // Keep bounded small observed pieces until stitching: each
                // can be below the area cutoff while their true union is not.
                if face.area < threshold(face.kind) {
                    guard smallCandidates < 512 else { rejected += 1;continue }
                    smallCandidates += 1
                }
                if [UInt8(6),7].contains(classes[seed]),face.area >= threshold(face.kind) {
                    openingComponents[seed] = component;openingIDs[seed] = identity
                    for t in component { openingOwner[t] = seed }
                } else if !backing.isEmpty {
                    face.sourceFaceIDs = ([identity]+backing.compactMap { openingIDs[$0] }).sorted {$0.uuidString < $1.uuidString}
                }
                faces.append(face)
            }
        }
        let reconstructed = ObservedEnvelopeSeams.reconcile(stitch(faces))
        let retained = reconstructed.filter { $0.area >= threshold($0.kind) }
        rejected += reconstructed.count-retained.count
        return Proposal(faces:retained,rejectedComponents:rejected)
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
