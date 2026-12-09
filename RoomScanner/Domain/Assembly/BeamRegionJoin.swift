import Foundation

/// A confirmed beam and supported shared contours can remove a room division.
/// Nearby small rooms without that evidence remain independent.
enum BeamRegionJoin {
    static func propose(_ floor:ProjectLayoutRevision.Floor) -> ProjectLayoutRevision.Floor {
        guard floor.house.allRooms.count <= 100 else { return floor }
        var result = floor
        for beam in (floor.architecturalFeatures ?? []).filter({$0.kind == .overheadBeam && $0.source == .manuallyConfirmed}).sorted(by:{$0.id.uuidString < $1.id.uuidString}) {
            guard let bottom = beam.bottomAboveFloor,let top = beam.topAboveFloor,bottom >= 1.8,top > bottom,beam.footprint.count >= 3 else { continue }
            let rooms = result.observationHouse.allRooms.filter { $0.joinedFromRoomIDs == nil }
            var candidates:[(UUID,UUID)] = []
            for i in rooms.indices { for j in rooms.indices where j > i && rooms[i].story == rooms[j].story {
                let a = rooms[i],b = rooms[j]
                guard (a.walls+b.walls).contains(where:{beam.sourceElementIDs.contains($0.id)}),
                      a.floorOutlineSource != .boundsEstimate,b.floorOutlineSource != .boundsEstimate else { continue }
                let left = a.floorPolygon.map(a.transform.apply),right = b.floorPolygon.map(b.transform.apply)
                var supported = false
                for k in left.indices {
                    let edge = Segment2D(start:left[k],end:left[(k+1)%left.count])
                    guard edge.length >= 0.1 else { continue }
                    for m in right.indices {
                        let other = Segment2D(start:right[m],end:right[(m+1)%right.count])
                        guard other.length >= 0.1,abs(cos(edge.angle-other.angle)) > 0.99999 else { continue }
                        let common = [edge.start,edge.end,other.start,other.end].filter { edge.distance(to:$0) < 0.00001 && other.distance(to:$0) < 0.00001 }
                        guard let first = common.first,let last = common.max(by:{ $0.distance(to:first) < $1.distance(to:first) }),first.distance(to:last) >= 0.1 else { continue }
                        let midpoint = (first+last)*0.5
                        if Polygon2D.contains(beam.footprint,midpoint) || beam.footprint.indices.contains(where:{ Segment2D(start:beam.footprint[$0],end:beam.footprint[($0+1)%beam.footprint.count]).distance(to:midpoint) < 0.02 }) { supported = true }
                    }
                }
                if supported { candidates.append((a.id,b.id)) }
            } }
            guard candidates.count == 1,let pair = candidates.first,let a = rooms.first(where:{$0.id == pair.0}),let b = rooms.first(where:{$0.id == pair.1}) else { continue }
            let name = a.name == b.name ? a.name : a.name+" / "+b.name
            if let joined = try? AdjustedRoomBoundaries.joining(a.id,b.id,name:name,in:result) { result = joined }
        }
        return result
    }
}
