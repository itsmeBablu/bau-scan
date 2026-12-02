import XCTest
@testable import RoomScanner

final class TechnicalMeshCoverageTests:XCTestCase {
    let point = TechnicalPoint3(x:0.1,y:1.1,z:-1.1)
    func testGreenRequiresRepeatedHighConfidenceAndDifferentViewpoint() {
        var grid = TechnicalMeshCoverage()
        let sample = TechnicalMeshCoverage.Sample(point:point,confidence:2)
        XCTAssertEqual(grid.quality(at:point),.weak)
        grid.observe([sample],camera:.init(x:0,y:1,z:0),timestamp:1,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.partial)
        grid.observe([sample],camera:.init(x:0,y:1,z:0),timestamp:2,trackingNormal:true)
        grid.observe([sample],camera:.init(x:0,y:1,z:0),timestamp:3,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.partial)
        grid.observe([sample],camera:.init(x:0.3,y:1,z:0),timestamp:4,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.observed)
    }
    func testWeakDepthTrackingLossUnknownConfidenceAndCapacity() {
        var grid = TechnicalMeshCoverage(capacity:1)
        grid.observe([.init(point:point,confidence:0)],camera:point,timestamp:1,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.weak)
        grid.observe([.init(point:point,confidence:2)],camera:point,timestamp:2,trackingNormal:false)
        XCTAssertEqual(grid.quality(at:point),.weak)
        grid.observe([.init(point:point,confidence:nil)],camera:point,timestamp:3,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.partial)
        grid.observe([.init(point:.init(x:8,y:8,z:8),confidence:2)],camera:point,timestamp:4,trackingNormal:true)
        XCTAssertEqual(grid.count,1)
        XCTAssertEqual(grid.quality(at:.init(x:8,y:8,z:8)),.weak)
    }
    func testOneFrameCannotBecomeGreenAndLostTrackingColoursKnownFacesRed() {
        var grid = TechnicalMeshCoverage()
        let sample = TechnicalMeshCoverage.Sample(point:point,confidence:2)
        grid.observe(Array(repeating:sample,count:100),camera:point,timestamp:1,trackingNormal:true)
        XCTAssertEqual(grid.quality(at:point),.partial)
        XCTAssertEqual(grid.faceMaterials(vertices:[point,point,point],indices:[0,1,2],trackingNormal:false),[0])
        XCTAssertEqual(grid.faceMaterials(vertices:[point],indices:[0,1,2],trackingNormal:true),[])
    }
}
