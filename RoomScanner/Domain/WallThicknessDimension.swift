import Foundation

/// Dimensions only supported accepted thicknesses. The wall graph may use a
/// visual fallback, but that fallback must never become a measurement annotation.
enum WallThicknessDimension {
    static let minimumWallLength = 0.5
    struct Item:Identifiable {
        var id:Int
        var thickness:Double
        var span:Segment2D
        var witnesses:[Segment2D]
        var ticks:[Segment2D]
        var textPosition:Point2D
        var source:ResolvedWall.ThicknessSource
    }
    static func items(house:House,graph:HouseWallGraph) -> [Item] {
        let solids = ResolvedWallGeometry.solids(house:house,graph:graph,planCut:true).filter { $0.bottom == 0 }
        let supported = house.allRooms.flatMap(\.walls).filter { RoomMeasurements.supportedThickness(for:$0) != nil }
        var result:[Item] = []
        for wall in graph.walls where wall.segment.length >= minimumWallLength {
            guard wall.thickness.isFinite,wall.thickness > 0,wall.thickness <= 2 else { continue }
            guard supported.contains(where:{wall.sourceWallIds.contains($0.id) && abs($0.thickness-wall.thickness) < 1e-8}) else { continue }
            let segment = wall.segment,d = segment.direction,n = segment.leftNormal,half = wall.thickness/2
            let polygons = solids.filter { $0.wallID == wall.id }.map(\.footprint)
            let inset = min(0.2,segment.length/3)
            let candidates:[(Point2D,Point2D)] = [(segment.start+d*inset,d * -1),(segment.end-d*inset,d)]
            // Witness lines start at actual solid wall faces, not a doorway cut.
            guard let (anchor,outward) = candidates.first(where:{ candidate in
                polygons.contains { polygon in
                    Polygon2D.contains(polygon,candidate.0+n*(half*0.9)) &&
                    Polygon2D.contains(polygon,candidate.0-n*(half*0.9))
                }
            }) else { continue }
            let station = anchor+outward*(inset+0.20)
            let span = Segment2D(start:station-n*half,end:station+n*half)
            let witnesses = [-1.0,1.0].map { sign in
                Segment2D(start:anchor+n*(half*sign),end:station+n*(half*sign)+outward*0.04)
            }
            let ticks = [span.start,span.end].map { point in
                Segment2D(start:point-d*0.035-n*0.025,end:point+d*0.035+n*0.025)
            }
            result.append(.init(id:wall.id,thickness:wall.thickness,span:span,witnesses:witnesses,ticks:ticks,
                textPosition:station+outward*0.45,source:wall.thicknessSource))
        }
        return result
    }
    static func label(_ item:Item,unit:MeasurementUnit,locale:Locale) -> String {
        MeasurementFormat.length(item.thickness,unit:unit,locale:locale)
    }
}
