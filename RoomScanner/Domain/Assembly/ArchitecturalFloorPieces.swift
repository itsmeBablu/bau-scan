import Foundation

/// Same observed room boundaries, with confirmed stair voids removed from the
/// derived floor solid. The landing outside the void is never subtracted.
enum ArchitecturalFloorPieces {
    struct LabelledPiece:Equatable {
        var roomID:UUID
        var landingID:UUID?
        var polygon:[Point2D]
    }
    /// Partition the existing floor solid at a confirmed level landing. The
    /// landing replaces its covered floor pieces, instead of adding a second
    /// coplanar surface. Elevated landings are independent observed surfaces.
    static func labelledPieces(house:House,features:[ArchitecturalFeature]) -> [LabelledPiece] {
        let landings = features.filter {
            $0.kind == .landing && ObservedStairSurface.vertices($0) != nil &&
            abs($0.bottomAboveFloor ?? .infinity) < 0.001
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        return pieces(house:house,features:features).flatMap { piece in
            var remaining = [piece.polygon],result:[LabelledPiece] = []
            for landing in landings {
                for indices in Polygon2D.triangulate(landing.footprint) {
                    let clip = [landing.footprint[indices.0],landing.footprint[indices.1],landing.footprint[indices.2]]
                    for polygon in remaining {
                        let intersection = Polygon2D.clip(polygon,byConvex:clip)
                        if intersection.count >= 3,Polygon2D.area(intersection) > 1e-8 {
                            result.append(.init(roomID:piece.roomID,landingID:landing.id,polygon:intersection))
                        }
                    }
                    remaining = remaining.flatMap { WallJunctions.subtract($0,convex:clip) }
                }
            }
            return result+remaining.map { .init(roomID:piece.roomID,landingID:nil,polygon:$0) }
        }
    }
    static func pieces(house:House,features:[ArchitecturalFeature]) -> [HouseFloorGeometry.Piece] {
        let voids = features.filter { $0.kind == .stairOpening && $0.source == .manuallyConfirmed }
        let clips = voids.flatMap { feature in
            Polygon2D.triangulate(feature.footprint).map { [feature.footprint[$0.0],feature.footprint[$0.1],feature.footprint[$0.2]] }
        }
        return HouseFloorGeometry.pieces(house:house).flatMap { piece in
            var fragments = [piece.polygon]
            for clip in clips { fragments = fragments.flatMap { WallJunctions.subtract($0,convex:clip) } }
            return fragments.map { HouseFloorGeometry.Piece(roomID:piece.roomID,polygon:$0) }
        }
    }
}
