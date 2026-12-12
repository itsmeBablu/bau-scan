import Foundation

/// Reconcile paired observed edges across mesh anchors. This does not invent a
/// missing face, bridge an unmatched gap, or infer glass from an empty boundary.
enum ObservedEnvelopeSeams {
    static func reconcile(_ input:[ArchitecturalEnvelope.Face],tolerance:Double = 0.02) -> [ArchitecturalEnvelope.Face] {
        guard tolerance.isFinite,(0.001...0.03).contains(tolerance),input.count <= 256,
              input.allSatisfy({ $0.vertices.count <= 128 }) else { return input }
        let allowed:Set<ArchitecturalEnvelope.Face.Kind> = [.floor,.wall,.ceiling,.slope]
        let faces = input.sorted { $0.id.uuidString < $1.id.uuidString }
        var offsets:[Int] = [],offset = 0
        for face in faces { offsets.append(offset);offset += face.vertices.count }
        let points = faces.flatMap(\.vertices)
        var parent = Array(points.indices)
        func root(_ value:Int) -> Int { var result = value;while parent[result] != result { result = parent[result] };return result }
        func unite(_ a:Int,_ b:Int) { let x = root(a),y = root(b);if x != y { parent[max(x,y)] = min(x,y) } }
        struct Edge { var face:Int;var first:Int;var second:Int }
        var edges:[Edge] = []
        for i in faces.indices where allowed.contains(faces[i].kind) && !faces[i].inferred && ArchitecturalEnvelope.validPolygon(faces[i]) {
            for j in faces[i].vertices.indices { edges.append(.init(face:i,first:offsets[i]+j,second:offsets[i]+(j+1)%faces[i].vertices.count)) }
        }
        // Bound pairwise work; large captures retain observed seams unchanged.
        guard edges.count <= 2500 else { return input }
        var proposals:[Int:[(Int,Bool)]] = [:]
        for i in edges.indices { for j in edges.indices where j > i && edges[i].face != edges[j].face {
            let a = edges[i],b = edges[j]
            guard points[a.first].distance(to:points[a.second]) >= 0.1,points[b.first].distance(to:points[b.second]) >= 0.1 else { continue }
            let same = points[a.first].distance(to:points[b.first]) <= tolerance && points[a.second].distance(to:points[b.second]) <= tolerance
            let reverse = points[a.first].distance(to:points[b.second]) <= tolerance && points[a.second].distance(to:points[b.first]) <= tolerance
            guard same != reverse else { continue }
            proposals[i,default:[]].append((j,reverse));proposals[j,default:[]].append((i,reverse))
        } }
        for i in proposals.keys.sorted() {
            guard let matches = proposals[i],matches.count == 1,let match = matches.first,
                  proposals[match.0]?.count == 1 else { continue }
            let a = edges[i],b = edges[match.0]
            unite(a.first,match.1 ? b.second : b.first);unite(a.second,match.1 ? b.first : b.second)
        }
        var clusters:[Int:[Int]] = [:]
        for i in points.indices { clusters[root(i),default:[]].append(i) }
        var revised = points
        let planes = faces.map { ObservedPlaneFit.fit($0.vertices,tolerance:0.001) }
        for members in clusters.values where members.count > 1 {
            let incident = faces.indices.filter { i in members.contains { $0 >= offsets[i] && $0 < offsets[i]+faces[i].vertices.count } }
            guard incident.count == members.count,incident.allSatisfy({planes[$0] != nil}) else { continue }
            // A welded corner needs no further projection. Refitting incident
            // planes must not introduce floating-point drift on repeated review.
            if let first = members.first,members.allSatisfy({points[$0] == points[first]}) { continue }
            let count = Double(members.count)
            let center = TechnicalPoint3(x:members.reduce(0){$0+points[$1].x}/count,y:members.reduce(0){$0+points[$1].y}/count,z:members.reduce(0){$0+points[$1].z}/count)
            guard let candidate = ObservedPlaneFit.closestIntersection(to:center,planes:incident.compactMap {planes[$0]},maximumMovement:tolerance) else { continue }
            guard members.allSatisfy({ points[$0].distance(to:candidate) <= tolerance }),
                  incident.allSatisfy({ abs(planes[$0]!.signedDistance(candidate)) <= 0.0001 }) else { continue }
            for member in members { revised[member] = candidate }
        }
        var result = faces
        for i in faces.indices {
            let vertices = Array(revised[offsets[i]..<(offsets[i]+faces[i].vertices.count)])
            guard vertices != faces[i].vertices else { continue }
            result[i].vertices = vertices;result[i].originalVertices = faces[i].originalVertices ?? faces[i].vertices
            guard ArchitecturalEnvelope.validPolygon(result[i]),abs(result[i].area-faces[i].area) <= max(0.01,faces[i].area*0.02) else { return input }
        }
        return result
    }
}
