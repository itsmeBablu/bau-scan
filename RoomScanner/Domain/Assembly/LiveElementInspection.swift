import Foundation
import simd

/// Ephemeral dimensions from a detected RoomPlan element, not a new depth
/// measurement or a saved survey assertion. Tap selection never edits geometry.
struct LiveElementInspection:Equatable {
    var id:UUID
    var category:String
    var isBox:Bool
    var length:Double
    var height:Double
    var depth:Double?
    var area:Double?
    var corners:[SIMD3<Float>]
    var areaTitle:String { isBox ? "Footprint area" : "Surface area" }
    var edges:[(SIMD3<Float>,SIMD3<Float>)] {
        if isBox,corners.count == 8 {
            return corners.indices.flatMap { i in [1,2,4].compactMap { bit in
                i & bit == 0 ? (corners[i],corners[i | bit]) : nil
            } }
        }
        return corners.indices.map { (corners[$0],corners[($0+1)%corners.count]) }
    }
    static func element(_ id:UUID,in scan:ScanInput) -> Self? {
        guard scan.surfaces.count <= 1000,scan.objects.count <= 1000 else { return nil }
        let surfaces = scan.surfaces.filter {$0.id == id},objects = scan.objects.filter {$0.id == id}
        guard surfaces.count+objects.count == 1 else { return nil }
        if let object = objects.first {
            let d = object.dimensions
            guard [d.x,d.y,d.z].allSatisfy({$0.isFinite && $0 > 0}) else { return nil }
            let points = (0..<8).map { i in object.transform*SIMD4<Float>(i & 1 == 0 ? -d.x/2 : d.x/2,i & 2 == 0 ? -d.y/2 : d.y/2,i & 4 == 0 ? -d.z/2 : d.z/2,1) }.map { SIMD3($0.x,$0.y,$0.z) }
            guard points.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy(\.isFinite)}) else { return nil }
            return .init(id:id,category:object.category,isBox:true,length:Double(d.x),height:Double(d.y),depth:Double(d.z),area:Double(d.x)*Double(d.z),corners:points)
        }
        guard let surface = surfaces.first else { return nil }
        guard [surface.dimensions.x,surface.dimensions.y].allSatisfy({$0.isFinite && $0 > 0}) else { return nil }
        let points = ArchitecturalSurfaceOutline.corners(dimensions:surface.dimensions,transform:surface.transform,polygon:surface.polygonCorners)
        guard points.count >= 3 else { return nil }
        let local = surface.polygonCorners.map { Point2D(x:Double($0.x),y:Double($0.y)) }
        let area:Double?
        if local.isEmpty { area = Double(surface.dimensions.x)*Double(surface.dimensions.y) }
        else { area = Polygon2D.triangulation(local).complete ? Polygon2D.area(local) : nil }
        return .init(id:id,category:surface.category.rawValue,isBox:false,length:Double(surface.dimensions.x),height:Double(surface.dimensions.y),depth:nil,area:area,corners:points)
    }

    /// One bounded ray query on the user's double tap. Finite surface polygons
    /// and oriented furniture boxes share the live capture's world frame.
    static func select(origin:SIMD3<Float>,direction:SIMD3<Float>,scan:ScanInput,observed:TechnicalPoint3? = nil) -> Self? {
        guard [origin.x,origin.y,origin.z,direction.x,direction.y,direction.z].allSatisfy(\.isFinite),simd_length(direction) > 1e-6,
              scan.surfaces.count <= 1000,scan.objects.count <= 1000 else { return nil }
        let ids = scan.surfaces.map(\.id)+scan.objects.map(\.id)
        guard Set(ids).count == ids.count else { return nil }
        let ray = simd_normalize(direction)
        var maximum:Float = 8
        if let observed {
            let p = SIMD3<Float>(Float(observed.x),Float(observed.y),Float(observed.z))
            guard [p.x,p.y,p.z].allSatisfy(\.isFinite) else { return nil }
            maximum = min(maximum,simd_distance(origin,p)+0.12)
        }
        var hits:[(UUID,Float,Int)] = []
        for surface in scan.surfaces {
            let inverse = surface.transform.inverse,start = inverse*SIMD4(origin,1),delta = inverse*SIMD4(ray,0)
            guard abs(delta.z) > 1e-6 else { continue }
            let t = -start.z/delta.z,p = start+delta*t
            guard t.isFinite,t >= 0.1,t <= maximum,abs(p.x) <= surface.dimensions.x/2,abs(p.y) <= surface.dimensions.y/2 else { continue }
            if !surface.polygonCorners.isEmpty {
                let polygon = surface.polygonCorners.map { Point2D(x:Double($0.x),y:Double($0.y)) },point = Point2D(x:Double(p.x),y:Double(p.y))
                guard (3...128).contains(polygon.count),Polygon2D.contains(polygon,point) || polygon.indices.contains(where:{Segment2D(start:polygon[$0],end:polygon[($0+1)%polygon.count]).distance(to:point) < 1e-6}) else { continue }
            }
            hits.append((surface.id,t,surface.category.isOpening ? 0 : 2))
        }
        for object in scan.objects {
            guard [object.dimensions.x,object.dimensions.y,object.dimensions.z].allSatisfy({$0.isFinite && $0 > 0}) else { continue }
            let inverse = object.transform.inverse,start = inverse*SIMD4(origin,1),delta = inverse*SIMD4(ray,0),half = object.dimensions/2
            var low:Float = 0.1,high = maximum
            for axis in 0..<3 {
                guard start[axis].isFinite,delta[axis].isFinite else { high = -1;break }
                if abs(delta[axis]) < 1e-6 { if abs(start[axis]) > half[axis] { high = -1;break } }
                else {
                    let a = (-half[axis]-start[axis])/delta[axis],b = (half[axis]-start[axis])/delta[axis]
                    low = max(low,min(a,b));high = min(high,max(a,b))
                }
            }
            if low <= high { hits.append((object.id,low,1)) }
        }
        guard let nearest = hits.min(by:{$0.1 < $1.1}) else { return nil }
        let candidates = hits.filter {$0.1 <= nearest.1+0.02}.sorted { $0.2 == $1.2 ? $0.0.uuidString < $1.0.uuidString : $0.2 < $1.2 }
        return candidates.first.flatMap { element($0.0,in:scan) }
    }
}

extension LiveElementInspection {
    /// Cached details remain until the user leaves their visible context. This
    /// is not a new hit test, measurement, session action or readiness check.
    func remainsInView(camera:SIMD3<Float>,projected:[Point2D],viewport:Rect2D) -> Bool {
        guard !corners.isEmpty,corners.count <= 128,!projected.isEmpty,projected.count <= 128,
              projected.allSatisfy({$0.x.isFinite && $0.y.isFinite}),
              [camera.x,camera.y,camera.z].allSatisfy(\.isFinite),
              [viewport.minX,viewport.minY,viewport.maxX,viewport.maxY].allSatisfy(\.isFinite),viewport.width > 0,viewport.height > 0 else { return false }
        let low = corners.reduce(corners[0],simd_min),high = corners.reduce(corners[0],simd_max)
        guard simd_distance(camera,simd_clamp(camera,low,high)) <= 8 else { return false }
        let box = Rect2D.bounding(projected),marginX = viewport.width*0.15,marginY = viewport.height*0.15
        return box.maxX >= viewport.minX-marginX && box.minX <= viewport.maxX+marginX && box.maxY >= viewport.minY-marginY && box.minY <= viewport.maxY+marginY
    }
}
