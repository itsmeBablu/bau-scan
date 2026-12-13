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

/// Orthographic 3D editing camera. Axis-constrained dragging changes only one
/// world coordinate; a nearly end-on axis is rejected rather than amplified.
struct EnvelopeCornerProjection {
    enum Axis:String,CaseIterable { case x = "X",y = "Y",z = "Z" }
    let yaw:Double
    let pitch:Double
    func project(_ point:TechnicalPoint3) -> Point2D {
        .init(x:cos(yaw)*point.x-sin(yaw)*point.z,
              y:-sin(yaw)*sin(pitch)*point.x+cos(pitch)*point.y-cos(yaw)*sin(pitch)*point.z)
    }
    func moved(_ point:TechnicalPoint3,by delta:Point2D,along axis:Axis) -> TechnicalPoint3? {
        guard yaw.isFinite,pitch.isFinite,[point.x,point.y,point.z,delta.x,delta.y].allSatisfy(\.isFinite) else { return nil }
        let unit:TechnicalPoint3
        switch axis { case .x:unit = .init(x:1,y:0,z:0);case .y:unit = .init(x:0,y:1,z:0);case .z:unit = .init(x:0,y:0,z:1) }
        let direction = project(unit),squared = direction.x*direction.x+direction.y*direction.y
        guard squared > 0.04 else { return nil }
        let distance = (delta.x*direction.x+delta.y*direction.y)/squared
        guard distance.isFinite,abs(distance) <= 50 else { return nil }
        let result = TechnicalPoint3(x:point.x+unit.x*distance,y:point.y+unit.y*distance,z:point.z+unit.z*distance)
        return [result.x,result.y,result.z].allSatisfy({$0.isFinite && abs($0) < 100_000}) ? result : nil
    }
}
