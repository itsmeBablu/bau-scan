import Foundation

/// Splits continuous captures only at observed walls spanning the floor contour.
/// Open-plan labels alone never create an invented partition or measured area.
enum RoomRegionBuilder {
    static func rooms(from plan:FloorPlan, scan:ScanInput) -> [FloorPlan] {
        guard plan.floorOutlineSource != .boundsEstimate,plan.floorPolygon.count >= 3,plan.walls.count <= 500 else { return [plan] }
        var regions = [plan.floorPolygon]
        let boundaries = plan.walls.map { supportedBoundary($0.segment,walls:plan.walls) }.sorted { $0.length > $1.length }
        // A T-junction becomes a complete divider only after its supporting
        // corridor wall has separated a region. Revisit until topology settles.
        for _ in 0..<64 {
            let previousCount = regions.count
            for boundary in boundaries {
                regions = regions.flatMap { split($0,by:boundary) }
                guard regions.count <= 64 else { return [plan] }
            }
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

    private static func split(_ polygon:[Point2D],by wall:Segment2D) -> [[Point2D]] {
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
        guard a.count >= 3,b.count >= 3,Polygon2D.area(a) >= 1,Polygon2D.area(b) >= 1,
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
