import Foundation

/// Transient observation guidance, never persisted as accuracy or scan evidence.
/// Cells describe only surfaces actually sampled; unseen space stays unknown.
struct TechnicalMeshCoverage {
    enum Quality:UInt32 { case weak = 0,partial = 1,observed = 2 }
    struct Sample { let point:TechnicalPoint3; let confidence:UInt8? }
    private struct Key:Hashable { let x:Int; let y:Int; let z:Int }
    private struct Cell {
        var first:Double; var last:Double; var high = 0; var supported = 0
        var camera:TechnicalPoint3; var diverse = false
    }
    private var cells:[Key:Cell] = [:]
    private let capacity:Int
    init(capacity:Int = 40_000) { self.capacity = max(1,capacity) }
    var count:Int { cells.count }
    private func key(_ p:TechnicalPoint3) -> Key {
        .init(x:Int(floor(p.x/0.2)),y:Int(floor(p.y/0.2)),z:Int(floor(p.z/0.2)))
    }
    mutating func observe(_ samples:[Sample],camera:TechnicalPoint3,timestamp:Double,trackingNormal:Bool) {
        guard trackingNormal,timestamp.isFinite,TechnicalPointEditing.valid(camera) else { return }
        var visited = Set<Key>()
        for sample in samples where TechnicalPointEditing.valid(sample.point) {
            let location = key(sample.point)
            guard visited.insert(location).inserted else { continue }
            if var cell = cells[location] {
                guard timestamp-cell.last >= 0.25 else { continue }
                cell.last = timestamp
                if sample.confidence == 2 { cell.high = min(20,cell.high+1) }
                if sample.confidence != 0 { cell.supported = min(20,cell.supported+1) }
                cell.diverse = cell.diverse || camera.distance(to:cell.camera) >= 0.15
                cells[location] = cell
            } else if cells.count < capacity {
                cells[location] = Cell(first:timestamp,last:timestamp,high:sample.confidence == 2 ? 1 : 0,supported:sample.confidence == 0 ? 0 : 1,camera:camera)
            }
        }
    }
    func quality(at point:TechnicalPoint3) -> Quality {
        guard TechnicalPointEditing.valid(point),let cell = cells[key(point)] else { return .weak }
        guard cell.supported > 0 else { return .weak }
        return cell.high >= 3 && cell.diverse && cell.last-cell.first >= 0.8 ? .observed : .partial
    }
    func faceMaterials(vertices:[TechnicalPoint3],indices:[UInt32],trackingNormal:Bool) -> [UInt32] {
        guard indices.count.isMultiple(of:3),indices.allSatisfy({ Int($0) < vertices.count }) else { return [] }
        return stride(from:0,to:indices.count,by:3).map { offset in
            guard trackingNormal else { return Quality.weak.rawValue }
            let a = vertices[Int(indices[offset])],b = vertices[Int(indices[offset+1])],c = vertices[Int(indices[offset+2])]
            return quality(at:.init(x:(a.x+b.x+c.x)/3,y:(a.y+b.y+c.y)/3,z:(a.z+b.z+c.z)/3)).rawValue
        }
    }
}
