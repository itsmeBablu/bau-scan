import Foundation

/// Explicit cross-room conflicts; never averages incompatible door/window sizes.
enum SharedOpeningReview {
    struct Issue:Identifiable,Equatable {
        var first:UUID;var second:UUID;var reason:String
        var id:String { first.uuidString+"/"+second.uuidString }
    }
    static func issues(_ house:House) -> [Issue] {
        guard house.allRooms.count <= 100,house.allRooms.reduce(0,{$0+$1.openings.count}) <= 1000 else { return [] }
        let graph = HouseWallGraph(house:house)
        struct Candidate { var room:UUID;var opening:Opening;var center:Point2D;var hosts:Set<Int>;var angle:Double }
        let candidates = house.allRooms.flatMap { room in room.openings.map { opening in
            Candidate(room:room.id,opening:opening,center:room.transform.apply(opening.center),hosts:Set(graph.openingHosts.first(where:{$0.roomID == room.id && $0.openingID == opening.id})?.wallIDs ?? []),angle:opening.angle+room.transform.rotation)
        } }.sorted { $0.opening.id.uuidString < $1.opening.id.uuidString }
        var result:[Issue] = []
        for i in candidates.indices { for j in candidates.indices where j > i {
            let a = candidates[i],b = candidates[j]
            guard a.room != b.room,!a.hosts.isDisjoint(with:b.hosts),a.center.distance(to:b.center) <= 0.5,
                  abs(cos(a.angle-b.angle)) >= cos(3 * .pi/180) else { continue }
            let direction = Point2D(x:cos(a.angle),y:sin(a.angle)),delta = b.center-a.center
            let along = abs(delta.x*direction.x+delta.y*direction.y)
            guard along < min(a.opening.width,b.opening.width)*0.5 else { continue }
            var reasons:[String] = []
            if a.opening.kind != b.opening.kind { reasons.append("opening types differ") }
            if abs(a.opening.width-b.opening.width) > 0.05 { reasons.append("widths differ") }
            if abs(a.opening.height-b.opening.height) > 0.05 { reasons.append("heights differ") }
            if abs(a.opening.sillHeight-b.opening.sillHeight) > 0.05 { reasons.append("sill heights differ") }
            if along > 0.05 { reasons.append("positions along the shared wall differ") }
            if !reasons.isEmpty { result.append(.init(first:a.opening.id,second:b.opening.id,reason:reasons.joined(separator:"; "))) }
        } }
        return result
    }
}
