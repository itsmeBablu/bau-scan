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
