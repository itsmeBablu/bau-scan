import Foundation

/// Drawing-space placement only. Callers supply measured glyph-box dimensions;
/// room geometry, names, areas and dimensions are never edited to fit a label.
enum RoomLabelPlacement {
    struct Request {
        var id:UUID
        var polygon:[Point2D]
        var preferred:Point2D
        var width:Double
        var height:Double
    }
    struct Result { var centers:[UUID:Point2D];var unresolved:Set<UUID> }
    static func place(_ requests:[Request],spacing:Double = 2,obstacles:[Rect2D] = []) -> Result {
        guard requests.count <= 200,obstacles.count <= 20000,obstacles.allSatisfy({[$0.minX,$0.minY,$0.maxX,$0.maxY].allSatisfy(\.isFinite) && $0.maxX >= $0.minX && $0.maxY >= $0.minY}),Set(requests.map(\.id)).count == requests.count,spacing.isFinite,spacing >= 0 else { return .init(centers:[:],unresolved:Set(requests.map(\.id))) }
        var centers:[UUID:Point2D] = [:],occupied:[Rect2D] = obstacles,unresolved = Set<UUID>()
        // Small rooms have fewer alternatives. UUID breaks ties independently
        // of capture/dictionary iteration order.
        let valid = requests.filter { request in
            let accepted = (3...128).contains(request.polygon.count) && request.polygon.allSatisfy({$0.x.isFinite && $0.y.isFinite}) && request.width.isFinite && request.height.isFinite && request.width > 0 && request.height > 0 && request.preferred.x.isFinite && request.preferred.y.isFinite
            if !accepted { unresolved.insert(request.id) }
            return accepted
        }
        let sorted = valid.sorted {
            let a = Polygon2D.area($0.polygon),b = Polygon2D.area($1.polygon)
            return a == b ? $0.id.uuidString < $1.id.uuidString : a < b
        }
        for request in sorted {
            let p = request.polygon
            guard (3...128).contains(p.count),p.allSatisfy({$0.x.isFinite && $0.y.isFinite}),
                  request.preferred.x.isFinite,request.preferred.y.isFinite,request.width.isFinite,request.height.isFinite,
                  request.width > 0,request.height > 0 else { unresolved.insert(request.id);continue }
            let bounds = p.reduce(Rect2D.empty) { $0.union($1) }
            var candidates = [request.preferred,Polygon2D.interiorPoint(p)]
            for y in 1...9 { for x in 1...9 {
                candidates.append(.init(x:bounds.minX+bounds.width*Double(x)/10,y:bounds.minY+bounds.height*Double(y)/10))
            } }
            candidates.sort {
                let a = $0.distance(to:request.preferred),b = $1.distance(to:request.preferred)
                return a == b ? ($0.x == $1.x ? $0.y < $1.y : $0.x < $1.x) : a < b
            }
            var placed = false
            for center in candidates {
                let box = Rect2D(minX:center.x-request.width/2,minY:center.y-request.height/2,maxX:center.x+request.width/2,maxY:center.y+request.height/2)
                guard contained(box,in:p),!occupied.contains(where:{ other in
                    box.minX < other.maxX+spacing && box.maxX+spacing > other.minX && box.minY < other.maxY+spacing && box.maxY+spacing > other.minY
                }) else { continue }
                centers[request.id] = center;occupied.append(box);placed = true;break
            }
            if !placed { unresolved.insert(request.id) }
        }
        return .init(centers:centers,unresolved:unresolved)
    }
    static func contained(_ box:Rect2D,in polygon:[Point2D]) -> Bool {
        let corners:[Point2D] = [.init(x:box.minX,y:box.minY),.init(x:box.maxX,y:box.minY),.init(x:box.maxX,y:box.maxY),.init(x:box.minX,y:box.maxY)]
        func onBoundary(_ p:Point2D) -> Bool { polygon.indices.contains { Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count]).distance(to:p) <= 1e-8 } }
        guard corners.allSatisfy({ Polygon2D.contains(polygon,$0) || onBoundary($0) }) else { return false }
        // A re-entrant notch can pass between four inside corners. Reject any
        // room boundary segment entering the strict interior of the label box.
        for i in polygon.indices {
            let a = polygon[i],b = polygon[(i+1)%polygon.count],d = b-a
            var low = 0.0,high = 1.0
            for (origin,direction,minValue,maxValue) in [(a.x,d.x,box.minX+1e-8,box.maxX-1e-8),(a.y,d.y,box.minY+1e-8,box.maxY-1e-8)] {
                if abs(direction) < 1e-12 {
                    if origin <= minValue || origin >= maxValue { high = -1;break }
                } else {
                    let t = (minValue-origin)/direction,u = (maxValue-origin)/direction
                    low = max(low,min(t,u));high = min(high,max(t,u))
                }
            }
            if high > low { return false }
        }
        return true
    }
}
