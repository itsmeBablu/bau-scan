import Foundation

/// Full boundary containment in a simple host polygon. Testing corners alone
/// misses a re-entrant host notch crossed by an otherwise valid rectangle.
enum PolygonFootprintContainment {
    static func contains(_ footprint:[Point2D],in host:[Point2D],tolerance:Double = 1e-8) -> Bool {
        guard (3...512).contains(host.count),(3...128).contains(footprint.count),
              tolerance.isFinite,tolerance > 0,tolerance <= 1e-5,
              (host+footprint).allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
              Polygon2D.area(footprint) > tolerance*tolerance else { return false }
        func cross(_ a:Point2D,_ b:Point2D) -> Double { a.x*b.y-a.y*b.x }
        func covered(_ point:Point2D) -> Bool {
            Polygon2D.contains(host,point) || host.indices.contains {
                Segment2D(start:host[$0],end:host[($0+1)%host.count]).distance(to:point) <= tolerance
            }
        }
        guard footprint.allSatisfy(covered) else { return false }
        for i in footprint.indices {
            let a = footprint[i],b = footprint[(i+1)%footprint.count],d = b-a
            let lengthSquared = d.x*d.x+d.y*d.y
            guard lengthSquared > tolerance*tolerance else { return false }
            var cuts = [0.0,1.0]
            for j in host.indices {
                let c = host[j],e = host[(j+1)%host.count]-c
                let denominator = cross(d,e),offset = c-a
                if abs(denominator) > 1e-12 {
                    let t = cross(offset,e)/denominator,u = cross(offset,d)/denominator
                    if (0...1).contains(t),(0...1).contains(u) { cuts.append(t) }
                } else if abs(cross(offset,d)) <= tolerance*sqrt(lengthSquared) {
                    // Collinear overlap: partition at both host endpoints.
                    for point in [c,c+e] {
                        let relative = point-a
                        let t = (relative.x*d.x+relative.y*d.y)/lengthSquared
                        if (0...1).contains(t) { cuts.append(t) }
                    }
                }
            }
            cuts.sort()
            for k in 1..<cuts.count where cuts[k]-cuts[k-1] > 1e-12 {
                guard covered(a+d*((cuts[k]+cuts[k-1])/2)) else { return false }
            }
        }
        return true
    }
}
