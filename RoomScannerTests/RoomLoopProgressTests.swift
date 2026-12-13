import XCTest
@testable import RoomScanner

final class RoomLoopProgressTests:XCTestCase {
    func testClosedWalkCompletesButOutAndBackDoesNot() {
        var loop = RoomLoopProgress()
        let points:[TechnicalPoint3] = [.init(x:0,y:1,z:0),.init(x:0.8,y:1,z:0),.init(x:0.8,y:1,z:0.8),.init(x:0,y:1,z:0.8),.init(x:0,y:1,z:0)]
        for point in points { loop.observe(position:point,heading:0,trackingStable:true,hasRoomGeometry:true) }
        XCTAssertTrue(loop.completed)
        loop.reset()
        for x in [0.0,0.8,1.6,0.8,0] { loop.observe(position:.init(x:x,y:1,z:0),heading:0,trackingStable:true,hasRoomGeometry:true) }
        XCTAssertFalse(loop.completed)
    }
    func testFullViewingSweepCompletesButBackAndForthDoesNot() {
        var loop = RoomLoopProgress()
        for i in 0...16 { loop.observe(position:.init(x:0,y:1,z:0),heading:Double(i)*2 * .pi/16,trackingStable:true,hasRoomGeometry:true) }
        XCTAssertTrue(loop.completed)
        loop.reset()
        for i in [0,1,2,1,0,1,2,1,0] { loop.observe(position:.init(x:0,y:1,z:0),heading:Double(i) * .pi / 4,trackingStable:true,hasRoomGeometry:true) }
        XCTAssertFalse(loop.completed)
    }
    func testMissingGeometryAndTrackingLossCannotKeepGreen() {
        var loop = RoomLoopProgress()
        for i in 0...16 { loop.observe(position:.init(x:0,y:1,z:0),heading:Double(i)*2 * .pi/16,trackingStable:true,hasRoomGeometry:false) }
        XCTAssertFalse(loop.completed)
        for i in 0...16 { loop.observe(position:.init(x:0,y:1,z:0),heading:Double(i)*2 * .pi/16,trackingStable:true,hasRoomGeometry:true) }
        XCTAssertTrue(loop.completed)
        loop.observe(position:.init(x:0,y:1,z:0),heading:0,trackingStable:false,hasRoomGeometry:true)
        XCTAssertFalse(loop.completed)
    }
}
