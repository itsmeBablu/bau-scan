import Foundation

/// Combines independently observed architectural inventory with per-edge
/// coverage. A closed mesh is necessary but never sufficient for green.
enum EnvelopeReadinessEvidence {
    struct RequiredEdge {
        var id:UUID
        var geometryRevision:Int
        var category:RoomReviewReadiness.Category
        var instruction:String
    }
    static func evaluate(envelope:ArchitecturalEnvelope,requiredEdges:[RequiredEdge],coverage:ArchitecturalEdgeCoverage,trackingStable:Bool,inventoryVerified:Bool,conflicts:Set<UUID>) -> RoomReviewReadiness.Evidence {
        let closed = !envelope.analyze().missingOrInferredBoundary
        let features = requiredEdges.map { edge in
            RoomReviewReadiness.Feature(id:edge.id,category:edge.category,supported:coverage.supported(edge.id,geometryRevision:edge.geometryRevision),conflict:conflicts.contains(edge.id),instruction:edge.instruction)
        }
        return .init(trackingStable:trackingStable,boundaryConsistent:closed && conflicts.isEmpty,architecturalInventoryComplete:inventoryVerified && closed,features:features)
    }
}
