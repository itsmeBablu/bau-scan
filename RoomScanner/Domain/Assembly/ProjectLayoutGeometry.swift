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


extension ProjectLayoutRevision.Floor {
    /// One observed-space qualification for IFC geometry and report quantities.
    /// Unsupported shared roofs/stairs stay unresolved; no inferred caps or
    /// footprint-only height extrusion is promoted to an observed volume.
    var closedRoomEnvelopes:[UUID:ArchitecturalEnvelope] {
        let rooms = architecturalHouse.allRooms
        guard !rooms.isEmpty,rooms.count<=100,let envelope = self.envelope,
              envelope.faces.count<=2000,envelope.faces.reduce(0,{$0+$1.vertices.count})<=10_000,
              !(architecturalFeatures ?? []).contains(where:{$0.kind == .stairOpening}),
              envelope.faces.allSatisfy({[.floor,.wall,.slope,.ceiling].contains($0.kind)}) else { return [:] }
        var components:[ArchitecturalEnvelope]
        if rooms.count == 1 { components = [envelope] }
        else {
            // Topological grouping only; never quantize the exported vertices.
            // Same numerical connectivity scale as envelope closure analysis.
            var parent = Array(envelope.faces.indices),owners:[String:Int] = [:]
            func root(_ i:Int) -> Int {
                var i = i
                while parent[i] != i { i = parent[i] }
                return i
            }
            for i in envelope.faces.indices {
                for p in envelope.faces[i].vertices {
                    guard [p.x,p.y,p.z].allSatisfy({$0.isFinite && abs($0)<100_000}) else { return [:] }
                    let key = [p.x,p.y,p.z].map {String(($0/0.001).rounded())}.joined(separator:",")
                    if let other = owners[key] { parent[root(i)] = root(other) }
                    else { owners[key] = i }
                }
            }
            let groups = Dictionary(grouping:envelope.faces.indices,by:root)
            components = groups.values.map { indices in .init(faces:indices.sorted().map {envelope.faces[$0]}) }
        }
        guard components.count == rooms.count else { return [:] }
        var matched:[UUID:ArchitecturalEnvelope] = [:]
        for component in components {
            guard component.analyze().volume != nil else { return [:] }
            let bases = component.faces.filter {$0.kind == .floor}
            guard !bases.isEmpty,bases.allSatisfy({$0.vertices.allSatisfy {abs($0.y)<1e-6}}) else { return [:] }
            let footprints = bases.map {$0.vertices.map {Point2D(x:$0.x,y:-$0.z)}}
            let sum = footprints.reduce(0){$0+Polygon2D.area($1)}
            let candidates = rooms.filter { room in
                let boundary = room.floorPolygon.map(room.transform.apply),area = Polygon2D.area(boundary)
                return abs(sum-area)<1e-6 && abs(Polygon2D.unionArea(footprints)-area)<1e-6 &&
                    abs(footprints.reduce(0){$0+Polygon2D.intersectionArea([$1,boundary])}-area)<1e-6
            }
            guard candidates.count == 1,let room = candidates.first,matched[room.id] == nil else { return [:] }
            matched[room.id] = component
        }
        let boundaries = rooms.map {room in room.floorPolygon.map(room.transform.apply)}
        // Separately closed overlapping shells must not become double-counted
        // room volumes on one floor.
        guard abs(boundaries.reduce(0){$0+Polygon2D.area($1)}-Polygon2D.unionArea(boundaries))<1e-6 else { return [:] }
        return matched
    }
}
