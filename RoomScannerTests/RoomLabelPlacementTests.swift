import XCTest
@testable import RoomScanner

final class RoomLabelPlacementTests:XCTestCase {
    func testDimensionTextObstacleMovesRoomLabelWithoutChangingItsSizeOrRoom() throws {
        let request = RoomLabelPlacement.Request(id:UUID(),polygon:square,preferred:.init(x:5,y:5),width:3,height:1)
        let obstacle = Rect2D(minX:2,minY:4,maxX:8,maxY:6)
        let result = RoomLabelPlacement.place([request],spacing:0.2,obstacles:[obstacle])
        let placed = box(try XCTUnwrap(result.centers[request.id]),width:request.width,height:request.height)
        XCTAssertTrue(result.unresolved.isEmpty)
        XCTAssertNotEqual(result.centers[request.id],request.preferred)
        XCTAssertTrue(placed.maxY+0.2 <= obstacle.minY || placed.minY >= obstacle.maxY+0.2 || placed.maxX+0.2 <= obstacle.minX || placed.minX >= obstacle.maxX+0.2)
        XCTAssertTrue(RoomLabelPlacement.contained(placed,in:square))
        XCTAssertEqual(request.polygon,square);XCTAssertEqual(request.width,3)
        XCTAssertEqual(result.centers,RoomLabelPlacement.place([request],spacing:0.2,obstacles:[obstacle]).centers)
        let blocked = RoomLabelPlacement.place([request],obstacles:[.init(minX:0,minY:0,maxX:10,maxY:10)])
        XCTAssertEqual(blocked.unresolved,[request.id]);XCTAssertTrue(blocked.centers.isEmpty)
        let invalid = RoomLabelPlacement.place([request],obstacles:[.init(minX:.nan,minY:0,maxX:1,maxY:1)])
        XCTAssertEqual(invalid.unresolved,[request.id])
    }
    private let square:[Point2D] = [.zero,.init(x:10,y:0),.init(x:10,y:10),.init(x:0,y:10)]
    private func box(_ center:Point2D,width:Double,height:Double) -> Rect2D {
        .init(minX:center.x-width/2,minY:center.y-height/2,maxX:center.x+width/2,maxY:center.y+height/2)
    }
    func testSharedPreferredPositionsMoveLabelsDeterministicallyWithoutChangingRequests() throws {
        let first = RoomLabelPlacement.Request(id:UUID(),polygon:square,preferred:.init(x:5,y:5),width:4,height:1)
        let second = RoomLabelPlacement.Request(id:UUID(),polygon:square,preferred:first.preferred,width:4,height:1)
        let requests = [first,second]
        let result = RoomLabelPlacement.place(requests,spacing:0.2)
        XCTAssertTrue(result.unresolved.isEmpty)
        XCTAssertEqual(result.centers,RoomLabelPlacement.place(Array(requests.reversed()),spacing:0.2).centers)
        let a = box(try XCTUnwrap(result.centers[first.id]),width:4,height:1)
        let b = box(try XCTUnwrap(result.centers[second.id]),width:4,height:1)
        XCTAssertTrue(a.maxX+0.2 <= b.minX || b.maxX+0.2 <= a.minX || a.maxY+0.2 <= b.minY || b.maxY+0.2 <= a.minY)
        XCTAssertTrue(RoomLabelPlacement.contained(a,in:square));XCTAssertTrue(RoomLabelPlacement.contained(b,in:square))
        XCTAssertEqual(first.preferred,second.preferred)
        XCTAssertEqual(requests[0].polygon,square)
    }
    func testNotchCannotBeCrossedEvenWhenAllLabelCornersAreInsideRoom() {
        let notched:[Point2D] = [.zero,.init(x:10,y:0),.init(x:10,y:10),.init(x:6,y:10),.init(x:6,y:2),.init(x:4,y:2),.init(x:4,y:10),.init(x:0,y:10)]
        XCTAssertFalse(RoomLabelPlacement.contained(.init(minX:2,minY:1,maxX:8,maxY:4),in:notched))
        XCTAssertTrue(RoomLabelPlacement.contained(.init(minX:0.5,minY:3,maxX:3.5,maxY:5),in:notched))
    }
    func testOversizedOrInvalidLabelsAreExplicitlyUnresolvedWithoutChangingRoom() {
        let oversized = RoomLabelPlacement.Request(id:UUID(),polygon:square,preferred:.init(x:5,y:5),width:30,height:1)
        var invalid = oversized;invalid.id = UUID();invalid.width = .nan
        let result = RoomLabelPlacement.place([oversized,invalid])
        XCTAssertEqual(result.unresolved,[oversized.id,invalid.id])
        XCTAssertTrue(result.centers.isEmpty)
        XCTAssertEqual(oversized.polygon,square)
    }
}
