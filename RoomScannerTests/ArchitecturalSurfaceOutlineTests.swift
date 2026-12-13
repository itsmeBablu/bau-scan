import XCTest
import simd
@testable import RoomScanner

final class ArchitecturalSurfaceOutlineTests:XCTestCase {
    func testFiveSidedGableKeepsObservedPeakInsteadOfBoundingRectangle() {
        let polygon:[SIMD3<Float>] = [.init(-2,-1,0),.init(2,-1,0),.init(2,0,0),.init(0,2,0),.init(-2,0,0)]
        let transform = simd_float4x4.roomPlacement(x:3,y:2,z:5,yaw:.pi/2)
        let result = ArchitecturalSurfaceOutline.corners(dimensions:.init(4,3,0),transform:transform,polygon:polygon)
        XCTAssertEqual(result.count,5)
        XCTAssertEqual(result[3],SIMD3<Float>(3,4,5))
        XCTAssertEqual(polygon[3],SIMD3<Float>(0,2,0))
    }
    func testInclinedPolygonUsesItsObservedTransformAndClosedBoundaryOnce() {
        let t = simd_float4x4(columns:(SIMD4(1,0,0,0),SIMD4(0,0.70710677,0.70710677,0),SIMD4(0,-0.70710677,0.70710677,0),SIMD4(0,1,0,1)))
        let polygon:[SIMD3<Float>] = [.init(0,0,0),.init(4,0,0),.init(4,2,0),.init(0,2,0),.init(0,0,0)]
        let result = ArchitecturalSurfaceOutline.corners(dimensions:.init(4,2,0),transform:t,polygon:polygon)
        XCTAssertEqual(result.count,4)
        XCTAssertEqual(result[2].y,1+sqrt(2),accuracy:1e-6)
        XCTAssertEqual(result[2].z,sqrt(2),accuracy:1e-6)
    }
    func testRectangleOnlyWhenNoObservedPolygonExists() {
        XCTAssertEqual(ArchitecturalSurfaceOutline.corners(dimensions:.init(4,3,0),transform:matrix_identity_float4x4,polygon:[]).count,4)
        XCTAssertTrue(ArchitecturalSurfaceOutline.corners(dimensions:.init(4,3,0),transform:matrix_identity_float4x4,polygon:[.zero,.zero]).isEmpty)
    }
}
