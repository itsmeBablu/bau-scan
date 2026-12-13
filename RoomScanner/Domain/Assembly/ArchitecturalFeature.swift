import Foundation

/// Reviewable classifications carry evidence rather than inferring a room from
/// every short projected rectangle. Nil vertical evidence remains unknown.
struct ArchitecturalFeature:Codable,Equatable,Identifiable {
    enum Kind:String,Codable { case unresolved,partition,column,shaft,overheadBeam,stairFlight,landing,stairOpening,roofWindow }
    enum DecisionSource:String,Codable { case observed,manuallyConfirmed,inferred }
    var id:UUID
    var kind:Kind
    var source:DecisionSource
    var footprint:[Point2D]
    var bottomAboveFloor:Double?
    var topAboveFloor:Double?
    var sourceElementIDs:[UUID]
    var uncertainty:String?
    /// Overhead outlines and voids never partition the room at walking height.
    var partitionsRoom:Bool { [.partition,.shaft].contains(kind) }
    static func classifyVertical(id:UUID,footprint:[Point2D],bottom:Double?,top:Double?,continuousSpaceBelowObserved:Bool,sourceIDs:[UUID]) -> Self {
        let finite = bottom?.isFinite == true && top?.isFinite == true && (top ?? 0) > (bottom ?? 0)
        let overhead = finite && (bottom ?? 0) >= 1.8 && continuousSpaceBelowObserved
        return .init(id:id,kind:overhead ? .overheadBeam : .unresolved,source:.observed,footprint:footprint,bottomAboveFloor:bottom,topAboveFloor:top,sourceElementIDs:sourceIDs,uncertainty:overhead ? nil : "Review vertical extent and space below this feature")
    }
}

enum ArchitecturalFloorArea {
    static func net(room:FloorPlan,features:[ArchitecturalFeature]) -> Double {
        guard features.contains(where:{$0.kind == .stairOpening && $0.source == .manuallyConfirmed}) else { return Polygon2D.area(room.floorPolygon) }
        return net(boundary:room.floorPolygon.map(room.transform.apply),features:features)
    }
    static func net(house:House,features:[ArchitecturalFeature]) -> Double {
        guard features.contains(where:{$0.kind == .stairOpening && $0.source == .manuallyConfirmed}) else { return HouseMeasurements(house:house).floorArea }
        // Feature coordinates belong to a floor. Project sheets pass one floor;
        // do not apply an unassigned void to every level of an ordinary house.
        guard house.stories.count == 1 else { return HouseMeasurements(house:house).floorArea }
        return ProjectLayoutRevision.Floor(id:house.id,name:house.name,order:house.stories[0].index,elevation:nil,house:house,sources:[],architecturalFeatures:features).areas.netFloorArea
    }
    /// Subtract only confirmed openings intersecting this floor; landings remain.
    static func net(boundary:[Point2D],features:[ArchitecturalFeature]) -> Double {
        let voids = features.filter { $0.kind == .stairOpening && $0.source == .manuallyConfirmed }.flatMap { feature in
            Polygon2D.triangulate(feature.footprint).map { [feature.footprint[$0.0],feature.footprint[$0.1],feature.footprint[$0.2]] }
        }
        let triangles = Polygon2D.triangulate(boundary).map { [boundary[$0.0],boundary[$0.1],boundary[$0.2]] }
        var removed = 0.0
        for triangle in triangles {
            let clipped = voids.map { Polygon2D.clip($0,byConvex:triangle) }.filter { $0.count >= 3 }
            removed += Polygon2D.unionArea(clipped)
        }
        return max(0,Polygon2D.area(boundary)-removed)
    }
}

extension ArchitecturalFeature.Kind {
    var titleKey:String {
        switch self {
        case .unresolved:return "Unresolved feature"
        case .partition:return "Partition"
        case .column:return "Pillar"
        case .shaft:return "Shaft"
        case .overheadBeam:return "Overhead beam"
        case .stairFlight:return "Stair flight"
        case .landing:return "Landing"
        case .stairOpening:return "Stair opening"
        case .roofWindow:return "Roof window"
        }
    }
}
