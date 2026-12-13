import XCTest
@testable import RoomScanner

final class DrawingTextPlacementTests:XCTestCase {
    func testCollisionMovesTextPerpendicularWithoutChangingItsBoundsOrValue() throws {
        let origin = Point2D(x:50,y:50),bounds = Rect2D(minX:30,minY:45,maxX:70,maxY:55)
        let region = Rect2D(minX:0,minY:0,maxX:100,maxY:100)
        let result = try XCTUnwrap(DrawingTextPlacement.position(origin:origin,bounds:bounds,normal:.init(x:0,y:1),region:region,obstacles:[bounds],step:14))
        XCTAssertEqual(result,.init(x:50,y:64))
        XCTAssertEqual(DrawingTextPlacement.position(origin:origin,bounds:bounds,normal:.init(x:0,y:1),region:region,obstacles:[],step:14),origin)
        XCTAssertEqual(bounds.width,40);XCTAssertEqual(bounds.height,10)
    }
    func testPageEdgeTriesOppositeLaneAndFullyBlockedReturnsUnresolved() {
        let origin = Point2D(x:50,y:90),bounds = Rect2D(minX:30,minY:85,maxX:70,maxY:95)
        let region = Rect2D(minX:0,minY:0,maxX:100,maxY:100)
        XCTAssertEqual(DrawingTextPlacement.position(origin:origin,bounds:bounds,normal:.init(x:0,y:1),region:region,obstacles:[bounds],step:14),.init(x:50,y:76))
        XCTAssertNil(DrawingTextPlacement.position(origin:origin,bounds:bounds,normal:.init(x:0,y:1),region:region,obstacles:[region],step:14))
        XCTAssertNil(DrawingTextPlacement.position(origin:origin,bounds:bounds,normal:.init(x:0,y:2),region:region,obstacles:[],step:14))
    }
}
