import Foundation

/// Planar placement of a room within house coordinates.
/// Identity in v1; computed by multi-room alignment in v2.
public struct Transform2D: Codable, Equatable {
    public init(translation:Point2D,rotation:Double) { self.translation = translation;self.rotation = rotation }
    public var translation: Point2D
    /// Rotation around vertical axis, radians.
    public var rotation: Double

    public static let identity = Transform2D(translation: .zero, rotation: 0)

    public func apply(_ p: Point2D) -> Point2D {
        let c = cos(rotation), s = sin(rotation)
        return Point2D(x: c * p.x - s * p.y + translation.x, y: s * p.x + c * p.y + translation.y)
    }
}
