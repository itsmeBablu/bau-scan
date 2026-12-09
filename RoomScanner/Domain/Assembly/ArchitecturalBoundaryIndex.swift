import Foundation

/// Bounded spatial lookup for matching envelope edges; avoids scanning every
/// face and every corner for each live drawing edge. Ambiguity stays unknown.
struct ArchitecturalBoundaryIndex {
    private struct Cell:Hashable { var x:Int;var y:Int;var z:Int }
    private struct Edge { var faceID:UUID;var kind:ArchitecturalEnvelope.Face.Kind;var start:TechnicalPoint3;var end:TechnicalPoint3 }
    private var cells:[Cell:[Edge]] = [:]
    private let tolerance = 0.02
    init(_ faces:[ArchitecturalEnvelope.Face]) {
        guard faces.count <= 512,faces.allSatisfy({ $0.vertices.count <= 128 }) else { return }
        for face in faces {
            for i in face.vertices.indices {
                let a = face.vertices[i],b = face.vertices[(i+1)%face.vertices.count]
                guard valid(a),valid(b) else { continue }
                let edge = Edge(faceID:face.id,kind:face.kind,start:a,end:b)
                cells[cell(a),default:[]].append(edge)
                if cell(a) != cell(b) { cells[cell(b),default:[]].append(edge) }
            }
        }
    }
    func neighbour(faceID:UUID,start:TechnicalPoint3,end:TechnicalPoint3) -> ArchitecturalEnvelope.Face.Kind? {
        match(faceID:faceID,start:start,end:end)?.1
    }
    func neighbourID(faceID:UUID,start:TechnicalPoint3,end:TechnicalPoint3) -> UUID? {
        match(faceID:faceID,start:start,end:end)?.0
    }
    private func match(faceID:UUID,start:TechnicalPoint3,end:TechnicalPoint3) -> (UUID,ArchitecturalEnvelope.Face.Kind)? {
        guard valid(start),valid(end) else { return nil }
        let origin = cell(start)
        var matches:[UUID:ArchitecturalEnvelope.Face.Kind] = [:],checked = 0
        for x in -1...1 { for y in -1...1 { for z in -1...1 {
            for edge in cells[Cell(x:origin.x+x,y:origin.y+y,z:origin.z+z)] ?? [] where edge.faceID != faceID {
                checked += 1;guard checked <= 2048 else { return nil }
                if (start.distance(to:edge.start) < tolerance && end.distance(to:edge.end) < tolerance) || (start.distance(to:edge.end) < tolerance && end.distance(to:edge.start) < tolerance) { matches[edge.faceID] = edge.kind }
            }
        } } }
        guard matches.count == 1,let match = matches.first else { return nil }
        return (match.key,match.value)
    }
    private func cell(_ p:TechnicalPoint3) -> Cell { .init(x:Int(floor(p.x/tolerance)),y:Int(floor(p.y/tolerance)),z:Int(floor(p.z/tolerance))) }
    private func valid(_ p:TechnicalPoint3) -> Bool { [p.x,p.y,p.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) }
}
