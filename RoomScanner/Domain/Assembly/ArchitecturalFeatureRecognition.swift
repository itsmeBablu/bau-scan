import Foundation

/// Conservative proposals only. Neither a closed plan loop nor a low ceiling
/// proves a structural member: confirmation retains the observed footprint.
enum ArchitecturalFeatureRecognition {
    static func candidates(_ floor:ProjectLayoutRevision.Floor) -> [ArchitecturalFeature] {
        let rooms = floor.observationHouse.allRooms
        guard rooms.count <= 100,rooms.reduce(0,{$0+$1.walls.count}) <= 2000 else { return [] }
        let classified = Set((floor.architecturalFeatures ?? []).flatMap(\.sourceElementIDs))
        var result:[ArchitecturalFeature] = []
        for room in rooms {
            let walls = room.walls.filter { $0.confidence != .low && $0.length >= 0.1 && !classified.contains($0.id) }
            var visited = Set<UUID>()
            for seed in walls.sorted(by:{$0.id.uuidString < $1.id.uuidString}) where !visited.contains(seed.id) {
                var group = [seed],queue = [seed];visited.insert(seed.id)
                while let wall = queue.popLast() {
                    for next in walls where !visited.contains(next.id) && [wall.start,wall.end].contains(where:{p in min(p.distance(to:next.start),p.distance(to:next.end)) <= 0.03}) {
                        visited.insert(next.id);group.append(next);queue.append(next)
                    }
                }
                guard (3...8).contains(group.count),group.allSatisfy({$0.height.isFinite && $0.height >= 1.8}),
                      !room.openings.contains(where:{opening in group.contains(where:{$0.id == opening.wallID})}) else { continue }
                var remaining = group.filter {$0.id != seed.id},loop = [seed.start,seed.end]
                while !remaining.isEmpty {
                    let end = loop.last!
                    let matches = remaining.indices.filter { min(end.distance(to:remaining[$0].start),end.distance(to:remaining[$0].end)) <= 0.03 }
                    guard matches.count == 1,let i = matches.first else { break }
                    let next = remaining.remove(at:i)
                    loop.append(end.distance(to:next.start) <= 0.03 ? next.end : next.start)
                }
                guard remaining.isEmpty,let last = loop.last,last.distance(to:loop[0]) <= 0.03 else { continue }
                loop.removeLast()
                let world = loop.map(room.transform.apply),boundary = room.floorPolygon.map(room.transform.apply)
                guard Polygon2D.triangulation(world).complete,Polygon2D.area(world) >= 0.01,
                      Polygon2D.area(world) <= 2.25,
                      RoomLabelPlacement.contained(Rect2D.bounding(world),in:boundary),
                      world.allSatisfy({ point in boundary.indices.allSatisfy { Segment2D(start:boundary[$0],end:boundary[($0+1)%boundary.count]).distance(to:point) > 0.08 } }),
                      world.allSatisfy({a in world.allSatisfy({a.distance(to:$0) <= 2.2})}) else { continue }
                let ids = group.map(\.id).sorted {$0.uuidString < $1.uuidString}
                result.append(.init(id:ids[0],kind:.column,source:.inferred,footprint:world,bottomAboveFloor:nil,topAboveFloor:group.map(\.height).min(),sourceElementIDs:ids,uncertainty:"Closed wall loop suggests a pillar or shaft. Confirm floor contact and height."))
            }
        }
        // A narrow horizontal observed face can be a beam underside, but may
        // also be a bulkhead. Never invent its top or assume clear space below.
        for face in floor.envelope?.faces ?? [] where !face.inferred && [.overhead,.ceiling].contains(face.kind) && !classified.contains(face.id) {
            guard face.vertices.count == 4,ArchitecturalEnvelope.validPolygon(face),
                  let slope = face.slopeFromHorizontal,slope < 3,
                  let bottom = face.vertices.map(\.y).min(),bottom >= 1.8,
                  face.vertices.allSatisfy({abs($0.y-bottom) <= 0.03}) else { continue }
            let p = face.vertices.map { Point2D(x:$0.x,y:-$0.z) }
            let lengths = p.indices.map { p[$0].distance(to:p[($0+1)%p.count]) }
            guard let short = lengths.min(),let long = lengths.max(),short >= 0.1,short <= 1,long >= short*3,
                  rooms.contains(where:{face.area <= Polygon2D.area($0.floorPolygon)*0.35 && RoomLabelPlacement.contained(Rect2D.bounding(p),in:$0.floorPolygon.map($0.transform.apply))}) else { continue }
            result.append(.init(id:face.id,kind:.overheadBeam,source:.inferred,footprint:p,bottomAboveFloor:bottom,topAboveFloor:nil,sourceElementIDs:[face.id],uncertainty:"Observed narrow underside suggests a beam or bulkhead. Confirm its top and clear space below."))
        }
        return result.sorted {$0.id.uuidString < $1.id.uuidString}
    }
}
