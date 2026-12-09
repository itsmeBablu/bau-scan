import Foundation

extension ProjectLayoutRevision.Floor {
    struct Areas:Codable,Equatable {
        var observedFloorArea:Double
        var confirmedStairVoidArea:Double
        var netFloorArea:Double
        var boundaryComplete:Bool
    }
    var areas:Areas {
        let rooms = architecturalHouse.allRooms
        let polygons = rooms.map { $0.floorPolygon.map($0.transform.apply) }.filter { $0.count >= 3 }
        let complete = !rooms.isEmpty && rooms.allSatisfy { $0.floorPolygon.count >= 3 && $0.floorOutlineSource != .boundsEstimate && Polygon2D.triangulation($0.floorPolygon).complete && PlanBoundaryReview.issues($0).isEmpty }
        let total = Polygon2D.unionArea(polygons)
        // Clip convex triangles on both sides. A concave stair void clipped as
        // one polygon can form disconnected pieces and an invalid bridged ring.
        let voids = (architecturalFeatures ?? []).filter { $0.kind == .stairOpening && $0.source == .manuallyConfirmed }.flatMap { feature in
            Polygon2D.triangulate(feature.footprint).map { [feature.footprint[$0.0],feature.footprint[$0.1],feature.footprint[$0.2]] }
        }
        var intersections:[[Point2D]] = []
        for polygon in polygons {
            for triangle in Polygon2D.triangulate(polygon) {
                let clipper = [polygon[triangle.0],polygon[triangle.1],polygon[triangle.2]]
                for opening in voids {
                    let clipped = Polygon2D.clip(opening,byConvex:clipper)
                    if clipped.count >= 3 { intersections.append(clipped) }
                }
            }
        }
        let removed = Polygon2D.unionArea(intersections)
        return Areas(observedFloorArea:total,confirmedStairVoidArea:removed,netFloorArea:max(0,total-removed),boundaryComplete:complete)
    }
}
