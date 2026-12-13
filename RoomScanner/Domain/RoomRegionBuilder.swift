import Foundation

/// Splits continuous captures only at observed walls spanning the floor contour.
/// Open-plan labels alone never create an invented partition or measured area.
enum RoomRegionBuilder {
    static func rooms(from plan:FloorPlan, scan:ScanInput,minimumRegionArea:Double = 1,useConnectedDividers:Bool = false) -> [FloorPlan] {
        guard minimumRegionArea.isFinite,(0.1...1).contains(minimumRegionArea) else { return [plan] }
        guard plan.floorOutlineSource != .boundsEstimate,plan.floorPolygon.count >= 3,plan.walls.count <= 500 else { return [plan] }
        var regions = [plan.floorPolygon]
        let boundaries = plan.walls.map { supportedBoundary($0.segment,walls:plan.walls) }.sorted { $0.length > $1.length }
        // A T-junction becomes a complete divider only after its supporting
        // corridor wall has separated a region. Revisit until topology settles.
        for _ in 0..<64 {
            let previousCount = regions.count
            for boundary in boundaries {
                regions = regions.flatMap { split($0,by:boundary,minimumArea:minimumRegionArea) }
                guard regions.count <= 64 else { return [plan] }
            }
            if useConnectedDividers {
                regions = regions.flatMap { splitConnectedDivider($0,walls:plan.walls,openings:plan.openings,minimumArea:minimumRegionArea) }
            }
            guard regions.count <= 64 else { return [plan] }
            if regions.count == previousCount { break }
        }
        guard regions.count > 1 else { return [plan] }
        let total = regions.reduce(0) { $0+Polygon2D.area($1) }
        guard abs(total-Polygon2D.area(plan.floorPolygon)) < 0.01 else { return [plan] }
        // Stable order/IDs for reopening and for photo/note room associations.
        regions.sort { a,b in
            let x = Rect2D.bounding(a).center,y = Rect2D.bounding(b).center
            return x.x == y.x ? x.y < y.y : x.x < y.x
        }
        var rooms = regions.enumerated().map { index,polygon in
            var room = plan
            room.id = identifier(plan.id,index:index); room.sourceCaptureID = scan.id
            room.floorPolygon = polygon; room.floorOutlineSource = .wallBoundary
            room.walls = polygon.indices.compactMap { i in
                let edge = Segment2D(start:polygon[i],end:polygon[(i+1)%polygon.count])
                guard let source = plan.walls.filter({ parallel($0.segment,edge) && $0.segment.distance(to:edge.midpoint) < 0.26 })
                    .min(by:{ $0.segment.distance(to:edge.midpoint) < $1.segment.distance(to:edge.midpoint) }) else { return nil }
                return source
            }
            room.openings = plan.openings.filter { opening in room.walls.contains { $0.id == opening.wallID && $0.segment.distance(to:opening.center) < 0.26 } }
            room.objects = plan.objects.filter { object in regions.firstIndex(where:{ Polygon2D.contains($0,object.center) }) == index }
            let labels = (scan.sections ?? []).filter { Polygon2D.contains(polygon,Point2D(projecting:$0.center)) }.map(\.label)
            room.label = labels.first(where:{ $0 != .unidentified }) ?? .unidentified
            room.name = RoomNaming().proposedName(for:labels,existingNames:[])
            return room
        }
        // Polygon edges describe room boundaries, not every observed surface.
        // Keep partial interior walls and unhosted openings rather than losing
        // scan evidence merely because one other wall split the floor.
        func owner(_ point:Point2D) -> Int {
            rooms.indices.min { distance(point,to:rooms[$0].floorPolygon) < distance(point,to:rooms[$1].floorPolygon) } ?? 0
        }
        let boundaryWallIDs = rooms.map { Set($0.walls.map(\.id)) }
        // Region polygons support names/areas. They must not trim, reverse or
        // extend the original RoomPlan wall segments used for 2D/3D geometry.
        for index in rooms.indices {
            rooms[index].walls = plan.walls.filter {
                boundaryWallIDs[index].contains($0.id) || owner($0.segment.midpoint) == index
            }
            rooms[index].openings = []
            rooms[index].objects = plan.objects.filter { owner($0.center) == index }
        }
        for opening in plan.openings {
            let hosts = rooms.indices.filter { index in rooms[index].walls.contains { $0.id == opening.wallID } }
            for index in hosts.isEmpty ? [owner(opening.center)] : hosts {
                rooms[index].openings.append(opening)
            }
        }
        return rooms
    }

    private static func distance(_ point:Point2D,to polygon:[Point2D]) -> Double {
        if Polygon2D.contains(polygon,point) { return 0 }
        return polygon.indices.map { Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count]).distance(to:point) }.min() ?? .infinity
    }

    /// Exact connected bent dividers. No wall extension or endpoint snapping:
    /// uncertainty in captured junctions belongs in Adjust Plan, not a guessed
    /// room boundary. Branches/crossings are left for graph-level review.
    private static func splitConnectedDivider(_ polygon:[Point2D],walls:[Wall],openings:[Opening],minimumArea:Double) -> [[Point2D]] {
        guard polygon.count <= 256,Polygon2D.triangulation(polygon).complete else { return [polygon] }
        let epsilon = 1e-6
        func edgeDistance(_ p:Point2D) -> Double {
            polygon.indices.map {Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count]).distance(to:p)}.min() ?? .infinity
        }
        let observed = walls.filter {$0.confidence >= .medium}
        // A threshold is a walking-height boundary edge, never a wall solid.
        // Require an explicit compatible host and supported jamb endpoints.
        let thresholds = openings.compactMap { opening -> Segment2D? in
            guard opening.kind == .door || opening.kind == .opening,
                  opening.confidence >= .medium,opening.width.isFinite,opening.width >= 0.1,
                  opening.sillHeight.isFinite,opening.sillHeight >= 0,opening.sillHeight <= 0.05,
                  opening.height.isFinite,opening.height >= 1,
                  let hostID = opening.wallID,observed.filter({$0.id == hostID}).count == 1,
                  let host = observed.first(where:{$0.id == hostID}) else { return nil }
            let edge = opening.segment,n = host.segment.leftNormal,d = edge.midpoint-host.start
            guard parallel(edge,host.segment),abs(d.x*n.x+d.y*n.y)<=epsilon else { return nil }
            // Host already spanning the opening needs no second overlapping edge.
            if observed.contains(where:{$0.segment.distance(to:edge.start)<=epsilon && $0.segment.distance(to:edge.end)<=epsilon}) { return nil }
            func supported(_ p:Point2D) -> Bool {
                // A captured jamb may meet the middle of a perpendicular wall.
                // The planar graph subdivides that exact T-junction; requiring
                // a stored endpoint here would discard valid observed support.
                edgeDistance(p)<=epsilon || observed.contains {$0.segment.distance(to:p)<=epsilon}
            }
            guard supported(edge.start),supported(edge.end) else { return nil }
            return edge
        }
        func hasInteriorInterval(_ edge:Segment2D) -> Bool {
            // A whole observed wall may span several regions. Its midpoint can
            // lie outside this one even when an interior interval closes a room.
            // Clip only graph support, never the source wall used for geometry.
            let d = edge.end-edge.start
            var cuts = [0.0,1.0]
            for i in polygon.indices {
                let a = polygon[i],b = polygon[(i+1)%polygon.count],e = b-a
                let cross = d.x*e.y-d.y*e.x
                guard abs(cross)>1e-12 else { continue }
                let delta = a-edge.start
                let t = (delta.x*e.y-delta.y*e.x)/cross
                let u = (delta.x*d.y-delta.y*d.x)/cross
                if t>0,t<1,u>=0,u<=1 { cuts.append(t) }
            }
            cuts.sort()
            return zip(cuts,cuts.dropFirst()).contains { low,high in
                guard (high-low)*edge.length>epsilon else { return false }
                let p = edge.start+d*((low+high)*0.5)
                return Polygon2D.contains(polygon,p) && edgeDistance(p)>epsilon
            }
        }
        let segments = (observed.map(\.segment)+thresholds).filter { edge in
            edge.length >= 0.1 && hasInteriorInterval(edge)
        }.sorted { a,b in
            let x = [a.start.x,a.start.y,a.end.x,a.end.y],y = [b.start.x,b.start.y,b.end.x,b.end.y]
            return x.lexicographicallyPrecedes(y)
        }
        guard (2...100).contains(segments.count) else { return [polygon] }
        if let cells = planarCells(polygon,segments:segments,minimumArea:minimumArea) { return cells }
        var points:[Point2D] = [],links:[(Int,Int)] = []
        func node(_ point:Point2D) -> Int {
            if let i = points.firstIndex(where:{$0.distance(to:point)<=epsilon}) { return i }
            points.append(point);return points.count-1
        }
        for segment in segments {
            let a = node(segment.start),b = node(segment.end)
            if a != b,!links.contains(where:{($0.0 == a && $0.1 == b)||($0.0 == b && $0.1 == a)}) { links.append((a,b)) }
        }
        let adjacency = points.indices.map { i in links.compactMap {a,b in a == i ? b : b == i ? a : nil}.sorted() }
        for start in points.indices where edgeDistance(points[start])<=epsilon {
            for next in adjacency[start] {
                var path = [start,next],previous = start,current = next
                while path.count <= points.count,edgeDistance(points[current])>epsilon,adjacency[current].count == 2 {
                    guard let following = adjacency[current].first(where:{$0 != previous}),!path.contains(following) else { break }
                    previous = current;current = following;path.append(current)
                }
                guard path.count >= 3,edgeDistance(points[current])<=epsilon,current != start else { continue }
                let chain = path.map {points[$0]}
                // Endpoint adjacency cannot see a T/crossing in the middle of
                // a segment. Such junctions require graph subdivision; do not
                // silently pick one branch and call the resulting cells rooms.
                let chainEdges = zip(chain,chain.dropFirst()).map {Segment2D(start:$0,end:$1)}
                let hasUnresolvedJunction = segments.contains { observed in
                    if chainEdges.contains(where:{
                        ($0.start.distance(to:observed.start)<=epsilon && $0.end.distance(to:observed.end)<=epsilon) ||
                        ($0.start.distance(to:observed.end)<=epsilon && $0.end.distance(to:observed.start)<=epsilon)
                    }) { return false }
                    return chainEdges.contains { edge in
                        let d = edge.end-edge.start,e = observed.end-observed.start,delta = observed.start-edge.start
                        let cross = d.x*e.y-d.y*e.x
                        if abs(cross)<=1e-12 {
                            // Collinear overlap is also unresolved ownership.
                            return edge.distance(to:observed.midpoint)<=epsilon
                        }
                        let t = (delta.x*e.y-delta.y*e.x)/cross,u = (delta.x*d.y-delta.y*d.x)/cross
                        return t>epsilon && t<1-epsilon && u >= -epsilon && u <= 1+epsilon
                    }
                }
                guard !hasUnresolvedJunction else { continue }
                // Every segment must stay in the contour, not cut across an
                // exterior concavity. Final polygon checks reject self-crossing.
                guard zip(chain,chain.dropFirst()).allSatisfy({ a,b in
                    (1...9).allSatisfy {Polygon2D.contains(polygon,a+(b-a)*(Double($0)/10))}
                }) else { continue }
                var ring:[Point2D] = []
                for i in polygon.indices {
                    let a = polygon[i],b = polygon[(i+1)%polygon.count],edge = Segment2D(start:a,end:b)
                    ring.append(a)
                    let inserted = [chain[0],chain[chain.count-1]].filter {
                        edge.distance(to:$0)<=epsilon && $0.distance(to:a)>epsilon && $0.distance(to:b)>epsilon
                    }.sorted {$0.distance(to:a)<$1.distance(to:a)}
                    ring += inserted
                }
                guard let first = ring.firstIndex(where:{$0.distance(to:chain[0])<=epsilon}),
                      let last = ring.firstIndex(where:{$0.distance(to:chain[chain.count-1])<=epsilon}),first != last else { continue }
                func arc(_ from:Int,_ to:Int) -> [Point2D] {
                    var result = [ring[from]],index = from
                    while index != to { index = (index+1)%ring.count;result.append(ring[index]) }
                    return result
                }
                let interior = Array(chain.dropFirst().dropLast())
                let a = arc(first,last)+interior.reversed(),b = arc(last,first)+interior
                guard Polygon2D.triangulation(a).complete,Polygon2D.triangulation(b).complete,
                      Polygon2D.area(a)>=minimumArea,Polygon2D.area(b)>=minimumArea,
                      abs(Polygon2D.area(a)+Polygon2D.area(b)-Polygon2D.area(polygon))<1e-6 else { continue }
                return [a,b]
            }
        }
        return [polygon]
    }

    /// Subdivide observed intersections before walking bounded faces. This is
    /// confined to the connected-divider trial: no source endpoints are moved.
    /// Disconnected islands, dangling branches and overlapping ownership remain
    /// unresolved rather than becoming holes or arbitrarily selected rooms.
    private static func planarCells(_ polygon:[Point2D],segments:[Segment2D],minimumArea:Double) -> [[Point2D]]? {
        let epsilon = 1e-6
        let contour = polygon.indices.map {Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count])}
        func onBoundary(_ p:Point2D) -> Bool { contour.contains {$0.distance(to:p)<=epsilon} }
        let edges = contour+segments
        var cuts = edges.map {[$0.start,$0.end]}
        func cross(_ a:Point2D,_ b:Point2D) -> Double { a.x*b.y-a.y*b.x }
        for i in edges.indices {
            for j in edges.indices where j>i {
                let a = edges[i],b = edges[j],d = a.end-a.start,e = b.end-b.start,delta = b.start-a.start
                let denominator = cross(d,e)
                if abs(denominator)<=1e-12 {
                    // Coincident full edges are harmless; partial overlapping
                    // observations have unresolved surface ownership.
                    let same = (a.start.distance(to:b.start)<=epsilon && a.end.distance(to:b.end)<=epsilon) ||
                        (a.start.distance(to:b.end)<=epsilon && a.end.distance(to:b.start)<=epsilon)
                    if !same && (a.distance(to:b.midpoint)<=epsilon || b.distance(to:a.midpoint)<=epsilon) { return nil }
                    continue
                }
                let t = cross(delta,e)/denominator,u = cross(delta,d)/denominator
                guard t>=0,t<=1,u>=0,u<=1 else { continue }
                let p = a.start+d*t
                cuts[i].append(p);cuts[j].append(p)
            }
        }
        var points:[Point2D] = [],links:Set<[Int]> = []
        func node(_ p:Point2D) -> Int {
            if let index = points.firstIndex(where:{$0.distance(to:p)<=epsilon}) { return index }
            points.append(p);return points.count-1
        }
        for i in edges.indices {
            let ordered = cuts[i].sorted {$0.distance(to:edges[i].start)<$1.distance(to:edges[i].start)}
            for (a,b) in zip(ordered,ordered.dropFirst()) where a.distance(to:b)>epsilon {
                // Every contour crossing is already a cut. Retain only the
                // interior interval for this region; source walls stay whole.
                let midpoint = (a+b)*0.5
                guard onBoundary(midpoint) || Polygon2D.contains(polygon,midpoint) else { continue }
                let x = node(a),y = node(b)
                links.insert([min(x,y),max(x,y)])
                guard points.count<=512,links.count<=768 else { return nil }
            }
        }
        guard points.count<=512,links.count<=768 else { return nil }
        var adjacency = Array(repeating:[Int](),count:points.count)
        for link in links { adjacency[link[0]].append(link[1]);adjacency[link[1]].append(link[0]) }
        // A partial interior wall is retained as source evidence but contributes
        // no bounded face. Peel only leaves, never add a closing edge or remove
        // a cycle. Boundary nodes are protected by the observed floor contour.
        var leaves = points.indices.filter {!onBoundary(points[$0]) && adjacency[$0].count == 1}
        while let leaf = leaves.popLast() {
            guard !onBoundary(points[leaf]),adjacency[leaf].count == 1,let neighbor = adjacency[leaf].first else { continue }
            adjacency[leaf].removeAll();adjacency[neighbor].removeAll {$0 == leaf}
            if !onBoundary(points[neighbor]),adjacency[neighbor].count == 1 { leaves.append(neighbor) }
        }
        let active = Set(points.indices.filter {!adjacency[$0].isEmpty})
        guard active.allSatisfy({onBoundary(points[$0]) || adjacency[$0].count>=2}),
              let root = points.indices.first(where:{onBoundary(points[$0])}) else { return nil }
        var reached:Set<Int> = [root],pending = [root]
        while let current = pending.popLast() {
            for next in adjacency[current] where reached.insert(next).inserted { pending.append(next) }
        }
        guard reached == active else { return nil }
        for i in points.indices {
            adjacency[i].sort {
                let a = points[$0]-points[i],b = points[$1]-points[i]
                return atan2(a.y,a.x)<atan2(b.y,b.x)
            }
        }
        var visited:Set<[Int]> = [],cells:[[Point2D]] = []
        for start in points.indices {
            for next in adjacency[start] where !visited.contains([start,next]) {
                var a = start,b = next,ring:[Int] = []
                for _ in 0...links.count*2 {
                    guard visited.insert([a,b]).inserted else { return nil }
                    ring.append(a)
                    guard let reverse = adjacency[b].firstIndex(of:a) else { return nil }
                    let following = adjacency[b][(reverse+adjacency[b].count-1)%adjacency[b].count]
                    a = b;b = following
                    if a == start,b == next { break }
                }
                guard a == start,b == next else { return nil }
                let face = ring.map {points[$0]}
                if Polygon2D.signedArea(face)<=epsilon { continue } // exterior face
                guard Set(ring).count == ring.count,Polygon2D.triangulation(face).complete,
                      Polygon2D.area(face)>=minimumArea else { return nil }
                cells.append(face)
            }
        }
        guard (2...64).contains(cells.count),
              abs(cells.reduce(0){$0+Polygon2D.area($1)}-Polygon2D.area(polygon))<1e-6 else { return nil }
        return cells
    }

    /// Join only observed, nearly collinear support within the existing 25 cm
    /// endpoint tolerance. A free-standing partial wall cannot span an unknown gap.
    private static func supportedBoundary(_ segment:Segment2D,walls:[Wall]) -> Segment2D {
        let direction = segment.direction
        func projection(_ point:Point2D) -> Double {
            let delta = point-segment.start
            return delta.x*direction.x+delta.y*direction.y
        }
        let intervals = walls.compactMap { wall -> (Double,Double)? in
            guard parallel(segment,wall.segment) else { return nil }
            let delta = wall.segment.midpoint-segment.start
            guard abs(delta.x*segment.leftNormal.x+delta.y*segment.leftNormal.y) <= 0.15 else { return nil }
            let a = projection(wall.start),b = projection(wall.end)
            return (min(a,b),max(a,b))
        }.sorted { $0.0 < $1.0 }
        var low = 0.0,high = segment.length
        for _ in 0..<intervals.count {
            let before = high-low
            for interval in intervals where interval.0 <= high+0.25 && interval.1 >= low-0.25 {
                low = min(low,interval.0); high = max(high,interval.1)
            }
            if high-low == before { break }
        }
        return .init(start:segment.start+direction*low,end:segment.start+direction*high)
    }

    private static func split(_ polygon:[Point2D],by wall:Segment2D,minimumArea:Double) -> [[Point2D]] {
        guard wall.length > 0.5 else { return [polygon] }
        let normal = wall.leftNormal
        func distance(_ point:Point2D) -> Double {
            let delta = point-wall.start
            return delta.x*normal.x+delta.y*normal.y
        }
        var intersections:[Point2D] = []
        for i in polygon.indices {
            let a = polygon[i],b = polygon[(i+1)%polygon.count],da = distance(a),db = distance(b)
            if abs(da) < 0.00001 { intersections.append(a) }
            if da*db < -0.00000001 { intersections.append(a+(b-a)*(da/(da-db))) }
        }
        // A line through a contour vertex may be reported by both adjacent
        // edges, or follow an exterior edge before entering the room.
        var unique:[Point2D] = []
        for point in intersections where !unique.contains(where:{ $0.distance(to:point) < 0.001 }) { unique.append(point) }
        unique.sort {
            let a = $0-wall.start,b = $1-wall.start
            return a.x*wall.direction.x+a.y*wall.direction.y < b.x*wall.direction.x+b.y*wall.direction.y
        }
        guard unique.count >= 2,unique.allSatisfy({ wall.distance(to:$0) <= 0.25 }) else { return [polygon] }
        // Do not bridge the outside of a concave floor or join disconnected lobes.
        for (a,b) in zip(unique,unique.dropFirst()) {
            let midpoint = (a+b)*0.5
            guard Polygon2D.contains(polygon,midpoint) || Self.distance(midpoint,to:polygon) < 0.001 else { return [polygon] }
        }
        func clipped(sign:Double) -> [Point2D] {
            var result:[Point2D] = []
            for i in polygon.indices {
                let a = polygon[i],b = polygon[(i+1)%polygon.count],da = distance(a)*sign,db = distance(b)*sign
                if da >= 0 { result.append(a) }
                if (da >= 0) != (db >= 0) { result.append(a+(b-a)*(da/(da-db))) }
            }
            return Polygon2D.simplified(result,tolerance:0.001)
        }
        let a = clipped(sign:1),b = clipped(sign:-1)
        // The lower experimental threshold requires separate native topology
        // validation: lowering it globally also admits captured slivers.
        guard a.count >= 3,b.count >= 3,Polygon2D.area(a) >= minimumArea,Polygon2D.area(b) >= minimumArea,
              Polygon2D.triangulation(a).1,Polygon2D.triangulation(b).1 else { return [polygon] }
        return [a,b]
    }
    private static func parallel(_ a:Segment2D,_ b:Segment2D) -> Bool {
        abs(a.direction.x*b.direction.x+a.direction.y*b.direction.y) > 0.995
    }
    private static func identifier(_ source:UUID,index:Int) -> UUID {
        guard index > 0 else { return source }
        var bytes = source.uuid
        bytes.14 ^= UInt8((index >> 8)&255); bytes.15 ^= UInt8(index&255)
        return UUID(uuid:bytes)
    }
}
