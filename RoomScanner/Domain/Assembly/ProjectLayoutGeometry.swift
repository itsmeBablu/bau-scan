import Foundation

extension ProjectLayoutRevision.Floor {
    /// One policy for wall-face consumers: an accepted overhead/column
    /// classification must not remain a partition in another derived workflow.
    var excludedPartitionWallIDs:Set<UUID> {
        Set((architecturalFeatures ?? []).filter {
            ($0.kind == .overheadBeam && $0.source == .manuallyConfirmed) || ArchitecturalFeatureGeometry.column($0) != nil
        }.flatMap(\.sourceElementIDs))
    }
    /// A derived interpretation: classifications never erase captured walls from
    /// the accepted evidence snapshot. Changing classification is reversible.
    var observationHouse:House {
        var result = house
        let alternatives = Set(alternativeRoomIDs ?? [])
        for i in result.stories.indices { result.stories[i].rooms.removeAll { alternatives.contains($0.id) } }
        return result
    }
    var architecturalHouse:House {
        let overhead = excludedPartitionWallIDs
        var result = observationHouse
        for si in result.stories.indices { for ri in result.stories[si].rooms.indices {
            for wi in result.stories[si].rooms[ri].walls.indices {
                let wallID = result.stories[si].rooms[ri].walls[wi].id
                let roomID = result.stories[si].rooms[ri].id
                let candidates = (wallMeasurements ?? []).filter {
                    $0.wallIDs.contains(wallID) && ($0.roomIDs.contains(roomID) || !(Set($0.roomIDs).isDisjoint(with:result.stories[si].rooms[ri].joinedFromRoomIDs ?? []))) && $0.source != .unknown &&
                    ($0.thickness.map { $0.isFinite && $0 > 0 && $0 <= 2 } ?? false)
                }
                // Locked manual measurements take precedence over derived estimates.
                let measurement = candidates.first(where:{ $0.locked && $0.source == .manuallyVerified }) ?? candidates.first(where:{ $0.source == .manuallyVerified }) ?? candidates.first
                if let measurement,let thickness = measurement.thickness {
                    result.stories[si].rooms[ri].walls[wi].thickness = thickness
                    result.stories[si].rooms[ri].walls[wi].thicknessProvenance = measurement.source
                }
            }
            result.stories[si].rooms[ri].walls.removeAll { overhead.contains($0.id) }
            // Keep observed openings; an orphan host becomes explicitly unhosted.
            for oi in result.stories[si].rooms[ri].openings.indices {
                if let host = result.stories[si].rooms[ri].openings[oi].wallID,overhead.contains(host) { result.stories[si].rooms[ri].openings[oi].wallID = nil }
            }
        } }
        return result
    }
}


extension ProjectLayoutRevision.Floor {
    struct Overlap:Identifiable {
        var first:FloorPlan
        var second:FloorPlan
        var fraction:Double
        var id:String { first.id.uuidString+"/"+second.id.uuidString }
    }
    /// Overlap is a review hint, never a proof that two rooms are duplicates.
    var overlappingObservations:[Overlap] {
        let rooms = observationHouse.allRooms
        guard rooms.count <= 100 else { return [] }
        var result:[Overlap] = []
        for i in rooms.indices { for j in rooms.indices where j > i && rooms[i].story == rooms[j].story {
            let a = rooms[i],b = rooms[j]
            guard a.floorOutlineSource != .boundsEstimate,b.floorOutlineSource != .boundsEstimate,
                  a.floorPolygon.count <= 256,b.floorPolygon.count <= 256,
                  Polygon2D.triangulation(a.floorPolygon).complete,Polygon2D.triangulation(b.floorPolygon).complete else { continue }
            let p = a.floorPolygon.map(a.transform.apply),q = b.floorPolygon.map(b.transform.apply)
            let areaA = Polygon2D.area(p),areaB = Polygon2D.area(q),small = min(areaA,areaB)
            guard small > 0.1,max(areaA,areaB)/small <= 2.5 else { continue }
            let intersection = max(0,areaA+areaB-Polygon2D.unionArea([p,q]))
            if intersection/small >= 0.5 { result.append(.init(first:a,second:b,fraction:min(1,intersection/small))) }
        } }
        return result
    }
}
