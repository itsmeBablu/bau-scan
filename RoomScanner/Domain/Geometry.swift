@_exported import GeometryKit
import simd

// Compatibility names keep app/native Codable field shapes and callers intact.
// Re-exporting also makes the existing arithmetic operators visible to callers.
// The only implementation of portable geometry lives in GeometryKit.
typealias Point2D = GeometryKit.Point2D
typealias Size2D = GeometryKit.Size2D
typealias Segment2D = GeometryKit.Segment2D
typealias Rect2D = GeometryKit.Rect2D
typealias Polygon2D = GeometryKit.Polygon2D
typealias Transform2D = GeometryKit.Transform2D

extension simd_float4x4 {
    /// Translation (colonne 3).
    var translation: SIMD3<Float> { SIMD3(columns.3.x, columns.3.y, columns.3.z) }
    /// Local X axis (column 0), representing the 'width' direction of a RoomPlan surface.
    var xAxis: SIMD3<Float> { SIMD3(columns.0.x, columns.0.y, columns.0.z) }
    /// Axe Y local (colonne 1).
    var yAxis: SIMD3<Float> { SIMD3(columns.1.x, columns.1.y, columns.1.z) }
    /// Axe Z local (colonne 2).
    var zAxis: SIMD3<Float> { SIMD3(columns.2.x, columns.2.y, columns.2.z) }
}
