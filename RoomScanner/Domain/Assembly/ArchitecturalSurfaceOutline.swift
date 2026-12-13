import Foundation
import simd

/// Observed local-plane polygon takes precedence over its rectangular bounding
/// box. Gable walls and nonuniform wall tops must keep every observed corner.
enum ArchitecturalSurfaceOutline {
    static func corners(dimensions:SIMD3<Float>,transform:simd_float4x4,polygon:[SIMD3<Float>]) -> [SIMD3<Float>] {
        var local = polygon
        if local.isEmpty {
            guard dimensions.x.isFinite,dimensions.y.isFinite,dimensions.x > 0,dimensions.y > 0 else { return [] }
            let x = dimensions.x/2,y = dimensions.y/2
            local = [.init(-x,-y,0),.init(x,-y,0),.init(x,y,0),.init(-x,y,0)]
        }
        guard (3...128).contains(local.count),local.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy(\.isFinite)}) else { return [] }
        if local.count > 3,simd_distance(local[0],local[local.count-1]) < 1e-6 { local.removeLast() }
        let world = local.map { transform*SIMD4($0,1) }.map { SIMD3($0.x,$0.y,$0.z) }
        guard world.allSatisfy({[$0.x,$0.y,$0.z].allSatisfy(\.isFinite)}) else { return [] }
        return world
    }
}
