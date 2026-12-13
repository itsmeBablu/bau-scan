import Foundation

/// Shared derived geometry checks for manually confirmed architectural details.
/// This does not infer a beam from a short wall or assign measurement accuracy.
enum ArchitecturalFeatureGeometry {
    struct Beam {
        var id:UUID
        var footprint:[Point2D]
        var bottom:Double
        var top:Double
    }
    static func beam(_ feature:ArchitecturalFeature) -> Beam? {
        guard feature.kind == .overheadBeam,feature.source == .manuallyConfirmed,
              let bottom = feature.bottomAboveFloor,let top = feature.topAboveFloor,
              bottom.isFinite,top.isFinite,bottom >= 1.8,top > bottom,top < 100,
              (3...128).contains(feature.footprint.count),
              feature.footprint.allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
              Polygon2D.area(feature.footprint) > 1e-8,
              Polygon2D.triangulation(feature.footprint).complete else { return nil }
        return .init(id:feature.id,footprint:feature.footprint,bottom:bottom,top:top)
    }
    static func column(_ feature:ArchitecturalFeature) -> Beam? {
        guard feature.kind == .column,feature.source == .manuallyConfirmed,
              let bottom = feature.bottomAboveFloor,let top = feature.topAboveFloor,
              bottom.isFinite,top.isFinite,(0...0.1).contains(bottom),top > bottom,top < 100,
              (3...128).contains(feature.footprint.count),
              feature.footprint.allSatisfy({$0.x.isFinite && $0.y.isFinite}),
              Polygon2D.area(feature.footprint) > 1e-8,Polygon2D.triangulation(feature.footprint).complete else { return nil }
        return .init(id:feature.id,footprint:feature.footprint,bottom:bottom,top:top)
    }

}
