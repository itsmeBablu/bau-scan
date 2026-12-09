import Foundation

/// Survey envelope of a manually confirmed flight, not inferred individual
/// treads. First two footprint corners are its lower edge, last two upper.
enum ObservedStairSurface {
    static func vertices(_ feature:ArchitecturalFeature) -> [TechnicalPoint3]? {
        guard feature.source == .manuallyConfirmed,[.stairFlight,.landing].contains(feature.kind),
              feature.footprint.count == 4,Polygon2D.triangulation(feature.footprint).complete,
              let bottom = feature.bottomAboveFloor,let top = feature.topAboveFloor,
              bottom.isFinite,top.isFinite,top >= bottom,
              feature.kind != .stairFlight || top-bottom > 0.1,
              feature.kind != .landing || abs(top-bottom) < 0.001 else { return nil }
        let p = feature.footprint
        let low = (p[0]+p[1])*0.5,high = (p[2]+p[3])*0.5
        guard low.distance(to:high) >= 0.1 else { return nil }
        let result = p.indices.map { i in TechnicalPoint3(x:p[i].x,y:i < 2 ? bottom : top,z:-p[i].y) }
        let face = ArchitecturalEnvelope.Face(id:feature.id,kind:.overhead,vertices:result,inferred:false)
        return ArchitecturalEnvelope.validPolygon(face) ? result : nil
    }
}
