import simd
import Foundation
import CryptoKit

/// Viewpoint-diverse, per-edge observations. Repeated frames at one position do
/// not accumulate support, and a geometry revision invalidates old coverage.
struct ArchitecturalEdgeCoverage:Codable,Equatable {
    struct Observation:Codable,Equatable {
        var camera:TechnicalPoint3
        var direction:TechnicalPoint3
    }
    struct Edge:Codable,Equatable {
        var id:UUID
        var geometryRevision:Int
        var observations:[Observation]
        var conflict:Bool
    }
    private(set) var edges:[UUID:Edge] = [:]
    static let maximumEdges = 20_000
    /// Hash the pair instead of XOR: neighboring mesh face seeds and edge
    /// indices must never alias and accidentally share capture coverage.
    static func identity(surface:UUID,index:Int) -> UUID {
        var bytes = Array(SHA256.hash(data:Data((surface.uuidString+":"+String(index)).utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0f) | 0x80
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid:(bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
    }
    mutating func retain(_ ids:Set<UUID>) { edges = edges.filter { ids.contains($0.key) } }
    mutating func observe(id:UUID,geometryRevision:Int,camera:TechnicalPoint3,direction:TechnicalPoint3,visibleFraction:Double,depthAgreement:Bool,trackingStable:Bool) {
        guard edges[id] != nil || edges.count < Self.maximumEdges else { return }
        guard trackingStable,depthAgreement,visibleFraction.isFinite,visibleFraction >= 0.9,
              [camera.x,camera.y,camera.z,direction.x,direction.y,direction.z].allSatisfy(\.isFinite) else { return }
        var edge = edges[id].flatMap { $0.geometryRevision == geometryRevision ? $0 : nil } ?? Edge(id:id,geometryRevision:geometryRevision,observations:[],conflict:false)
        guard !edge.conflict else { return }
        let length = sqrt(direction.x*direction.x+direction.y*direction.y+direction.z*direction.z)
        guard length > 1e-8 else { return }
        let unit = TechnicalPoint3(x:direction.x/length,y:direction.y/length,z:direction.z/length)
        let diverse = edge.observations.allSatisfy { old in
            let dot = old.direction.x*unit.x+old.direction.y*unit.y+old.direction.z*unit.z
            return camera.distance(to:old.camera) >= 0.12 || dot < cos(12 * .pi/180)
        }
        if diverse,edge.observations.count < 8 { edge.observations.append(.init(camera:camera,direction:unit)) }
        edges[id] = edge
    }
    mutating func invalidate(id:UUID,geometryRevision:Int) {
        guard edges[id] != nil || edges.count < Self.maximumEdges else { return }
        edges[id] = Edge(id:id,geometryRevision:geometryRevision,observations:[],conflict:true)
    }
    mutating func beginReview(id:UUID,geometryRevision:Int) {
        guard edges[id] != nil || edges.count < Self.maximumEdges else { return }
        edges[id] = Edge(id:id,geometryRevision:geometryRevision,observations:[],conflict:false)
    }
    func supported(_ id:UUID,geometryRevision:Int) -> Bool {
        guard let edge = edges[id],edge.geometryRevision == geometryRevision,!edge.conflict else { return false }
        return edge.observations.count >= 2
    }
}

/// Keep a fixed reference for each review. Frame-to-frame comparisons alone
/// miss slow drift and changes in span when both endpoints move apart.
struct ArchitecturalEdgeReference {
    let start: SIMD3<Float>
    let end: SIMD3<Float>
    let revision: Int

    func changed(to a: SIMD3<Float>, _ b: SIMD3<Float>) -> Bool {
        simd_distance(start, a) > 0.05 || simd_distance(end, b) > 0.05 ||
            abs(simd_distance(start, end) - simd_distance(a, b)) > 0.02
    }
}

/// Transient only. An edge may be longer than the field of view. Its sections
/// can be visited in any order, but each must pass the same two-view test.
struct ArchitecturalSpanCoverage {
    private static let maxSections = 8
    private var sections = Array(repeating: ArchitecturalEdgeCoverage(), count: maxSections)
    private var references: [UUID: ArchitecturalEdgeReference] = [:]
    private var roomID: UUID?

    mutating func begin(room: UUID) {
        guard room != roomID else { return }
        self = Self()
        roomID = room
    }

    mutating func retain(_ ids: Set<UUID>) {
        references = references.filter { ids.contains($0.key) }
        for i in sections.indices { sections[i].retain(ids) }
    }

    mutating func observe(id: UUID, start: SIMD3<Float>, end: SIMD3<Float>,
                          camera: SIMD3<Float>, stable: Bool,
                          depthSupports: (SIMD3<Float>) -> Bool) -> (supported: Bool, changed: Bool) {
        let length = simd_distance(start, end)
        let previous = references[id]
        guard length.isFinite, length > 0.001,
              previous != nil || references.count < ArchitecturalEdgeCoverage.maximumEdges / Self.maxSections else {
            references.removeValue(forKey: id)
            for i in sections.indices { sections[i].discard(id) }
            return (false, true)
        }
        let changed = previous?.changed(to: start, end) ?? false
        if previous == nil || changed {
            references[id] = .init(start: start, end: end, revision: (previous?.revision ?? 0) + (changed ? 1 : 0))
        }
        guard let reference = references[id] else { return (false, true) }
        // Freeze subdivision until the reference changes. A few millimetres
        // of jitter near a threshold must not change which span an index means.
        let count = Int(min(Float(Self.maxSections), ceil(simd_distance(reference.start, reference.end) / 0.75)))
        let step = (end - start) / Float(count)
        var complete = true
        var previousEnd: Bool?
        for i in 0..<count {
            if sections[i].supported(id, geometryRevision: reference.revision) {
                previousEnd = nil
                continue
            }
            guard stable else { return (false, changed) }
            let a = start + step * Float(i)
            let b = i == count - 1 ? end : start + step * Float(i + 1)
            let middle = (a + b) / 2
            let first = previousEnd ?? depthSupports(a)
            let last = depthSupports(b)
            previousEnd = last
            guard first && last && depthSupports(middle) else { complete = false; continue }
            let direction = middle - camera
            sections[i].observe(id: id, geometryRevision: reference.revision,
                camera: .init(x: Double(camera.x), y: Double(camera.y), z: Double(camera.z)),
                direction: .init(x: Double(direction.x), y: Double(direction.y), z: Double(direction.z)),
                visibleFraction: 1, depthAgreement: true, trackingStable: true)
            if !sections[i].supported(id, geometryRevision: reference.revision) { complete = false }
        }
        return (complete && stable, changed)
    }
}

private extension ArchitecturalEdgeCoverage {
    mutating func discard(_ id: UUID) { edges.removeValue(forKey: id) }
}
