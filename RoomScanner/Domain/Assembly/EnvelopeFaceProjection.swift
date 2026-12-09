import Foundation

/// Local orthonormal face coordinates for editing; never flatten source data
/// into floor coordinates. Distance in the editor is distance in metres.
struct EnvelopeFaceProjection {
    let origin:TechnicalPoint3
    let u:TechnicalPoint3
    let v:TechnicalPoint3
    init?(_ face:ArchitecturalEnvelope.Face) {
        guard ArchitecturalEnvelope.validPolygon(face),face.vertices.count >= 3,
              let normal = ObservedPlaneFit.fit(face.vertices,tolerance:0.001)?.normal else { return nil }
        let origin = face.vertices[0]
        let edge = ObservedPlaneFit.subtract(face.vertices[1],origin)
        let length = sqrt(ObservedPlaneFit.dot(edge,edge))
        guard length > 1e-8 else { return nil }
        let u = ObservedPlaneFit.scale(edge,1/length)
        self.origin = origin;self.u = u
        v = .init(x:normal.y*u.z-normal.z*u.y,y:normal.z*u.x-normal.x*u.z,z:normal.x*u.y-normal.y*u.x)
    }
    func project(_ point:TechnicalPoint3) -> Point2D {
        let d = ObservedPlaneFit.subtract(point,origin)
        return .init(x:ObservedPlaneFit.dot(d,u),y:ObservedPlaneFit.dot(d,v))
    }
    func unproject(_ p:Point2D) -> TechnicalPoint3? {
        guard p.x.isFinite,p.y.isFinite else { return nil }
        let result = TechnicalPoint3(x:origin.x+u.x*p.x+v.x*p.y,y:origin.y+u.y*p.x+v.y*p.y,z:origin.z+u.z*p.x+v.z*p.y)
        return [result.x,result.y,result.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) ? result : nil
    }
}
