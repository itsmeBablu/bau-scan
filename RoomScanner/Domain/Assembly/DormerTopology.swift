import Foundation

/// Conservative observed topology, not a reconstruction of hidden roof fabric.
/// Missing/ambiguous cheeks, cap, window or main-slope junctions stay unknown.
enum DormerTopology {
    struct Proposal:Identifiable,Equatable {
        var id:UUID { frontFaceID }
        var frontFaceID:UUID
        var cheekFaceIDs:[UUID]
        var capFaceID:UUID
        var mainSlopeFaceIDs:[UUID]
        var observedWindowID:UUID
    }
    static func proposals(envelope:ArchitecturalEnvelope,windows:[ArchitecturalEnvelope.Face]) -> [Proposal] {
        let faces = envelope.faces
        guard faces.count <= 256,Set(faces.map(\.id)).count == faces.count,
              faces.allSatisfy({ $0.vertices.count <= 128 }) else { return [] }
        let floors = faces.filter { $0.kind == .floor && !$0.inferred }
        guard let datum = floors.flatMap(\.vertices).map(\.y).min() else { return [] }
        let index = ArchitecturalBoundaryIndex(faces)
        func neighbours(_ face:ArchitecturalEnvelope.Face) -> [ArchitecturalEnvelope.Face] {
            let ids = Set(face.vertices.indices.compactMap { index.neighbourID(faceID:face.id,start:face.vertices[$0],end:face.vertices[($0+1)%face.vertices.count]) })
            return faces.filter { ids.contains($0.id) && !$0.inferred }
        }
        let openings = InclinedOpening.proposals(observations:windows,envelope:envelope,includeVerticalHosts:true)
        var result:[Proposal] = []
        for front in faces where front.kind == .wall && !front.inferred {
            // A wall that extends down to the room floor could be an ordinary
            // gable/end wall. Do not label it a dormer from a window alone.
            guard let bottom = front.vertices.map(\.y).min(),bottom > datum+0.5,
                  let normal = ObservedPlaneFit.fit(front.vertices,tolerance:0.001)?.normal else { continue }
            let hosted = openings.filter { $0.hostFaceID == front.id }
            guard hosted.count == 1,let window = hosted.first else { continue }
            let adjacent = neighbours(front)
            let cheeks = adjacent.filter { face in
                guard face.kind == .wall,let n = ObservedPlaneFit.fit(face.vertices,tolerance:0.001)?.normal else { return false }
                return abs(ObservedPlaneFit.dot(n,normal)) < 0.1
            }
            let top = front.vertices.map(\.y).max() ?? bottom
            let upperNeighbours = Set(front.vertices.indices.compactMap { i -> UUID? in
                let a = front.vertices[i],b = front.vertices[(i+1)%front.vertices.count]
                guard abs(a.y-top) < 0.02,abs(b.y-top) < 0.02 else { return nil }
                return index.neighbourID(faceID:front.id,start:a,end:b)
            })
            let caps = adjacent.filter { upperNeighbours.contains($0.id) && ($0.kind == .ceiling || $0.kind == .slope) }
            guard cheeks.count == 2,caps.count == 1,let cap = caps.first else { continue }
            let left = Set(neighbours(cheeks[0]).filter { $0.kind == .slope && $0.id != cap.id }.map(\.id))
            let right = Set(neighbours(cheeks[1]).filter { $0.kind == .slope && $0.id != cap.id }.map(\.id))
            let slopes = left.intersection(right)
            guard !slopes.isEmpty else { continue }
            result.append(.init(frontFaceID:front.id,cheekFaceIDs:cheeks.map(\.id).sorted { $0.uuidString < $1.uuidString },capFaceID:cap.id,mainSlopeFaceIDs:slopes.sorted { $0.uuidString < $1.uuidString },observedWindowID:window.id))
        }
        return result.sorted { $0.id.uuidString < $1.id.uuidString }
    }
}
