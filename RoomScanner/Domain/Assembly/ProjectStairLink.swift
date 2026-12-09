import Foundation

struct ProjectStairLink:Codable,Equatable,Identifiable {
    var id:UUID
    var lowerFloorID:UUID
    var upperFloorID:UUID
    var lowerLandingID:UUID
    var upperLandingID:UUID
    var flightID:UUID?
    func validate(floors:[ProjectLayoutRevision.Floor]) throws {
        guard lowerFloorID != upperFloorID,
              let lower = floors.first(where:{ $0.id == lowerFloorID }),
              let upper = floors.first(where:{ $0.id == upperFloorID }),lower.order < upper.order,
              lower.architecturalFeatures?.contains(where:{ $0.id == lowerLandingID && $0.kind == .landing }) == true,
              upper.architecturalFeatures?.contains(where:{ $0.id == upperLandingID && $0.kind == .landing }) == true else { throw CocoaError(.fileReadCorruptFile) }
        if let low = lower.elevation,let high = upper.elevation,high <= low { throw CocoaError(.fileReadCorruptFile) }
        if let flightID {
            let owners = [lower,upper].filter { $0.architecturalFeatures?.contains(where:{$0.id == flightID && $0.kind == .stairFlight}) == true }
            guard owners.count == 1,let owner = owners.first,let datum = owner.elevation,
                  let feature = owner.architecturalFeatures?.first(where:{$0.id == flightID}),let points = ObservedStairSurface.vertices(feature),
                  let low = lower.elevation,let high = upper.elevation,
                  let lowerFeature = lower.architecturalFeatures?.first(where:{$0.id == lowerLandingID}),let lowerSurface = ObservedStairSurface.vertices(lowerFeature),
                  let upperFeature = upper.architecturalFeatures?.first(where:{$0.id == upperLandingID}),let upperSurface = ObservedStairSurface.vertices(upperFeature) else { throw CocoaError(.fileReadCorruptFile) }
            let startHeight = points[0].y+datum,endHeight = points[2].y+datum
            guard abs(startHeight-(lowerSurface[0].y+low)) <= 0.1,abs(endHeight-(upperSurface[0].y+high)) <= 0.1 else { throw CocoaError(.fileReadCorruptFile) }
            // These are layout-consistency gates, not a sensor accuracy claim.
            // Heights alone would connect a flight to an unrelated landing on
            // the opposite side of the building. All features use floor-space
            // x/y coordinates; floor elevation is added only above.
            func meets(_ edge:Segment2D,_ landing:ArchitecturalFeature) -> Bool {
                let boundary = landing.footprint
                return [edge.start,(edge.start+edge.end)*0.5,edge.end].allSatisfy { point in
                    Polygon2D.contains(boundary,point) || boundary.indices.contains { i in
                        Segment2D(start:boundary[i],end:boundary[(i+1)%boundary.count]).distance(to:point) <= 0.1
                    }
                }
            }
            guard meets(.init(start:feature.footprint[0],end:feature.footprint[1]),lowerFeature),
                  meets(.init(start:feature.footprint[2],end:feature.footprint[3]),upperFeature) else { throw CocoaError(.fileReadCorruptFile) }
        }
    }
}
