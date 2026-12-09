import XCTest
@testable import RoomScanner

final class FieldLengthCorrectionTests:XCTestCase {
    private func floor() -> ProjectLayoutRevision.Floor {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let p:[Point2D] = [.zero,.init(x:3,y:0),.init(x:3,y:3),.init(x:0,y:3)]
        room.floorPolygon = p;room.floorOutlineSource = .wallBoundary;room.openings = []
        room.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high) }
        return .init(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[],fieldWallLengths:[.init(wallID:room.walls[0].id,metres:3.2)])
    }
    func testExplicitCornerCorrectionMeetsFieldLengthWithoutScalingOtherWallsOrOriginal() throws {
        let original = floor(),wallID = original.house.allRooms[0].walls[0].id
        let result = try FieldLengthCorrection.propose(original,wallID:wallID)
        let before = original.house.allRooms[0],after = result.adjusted.house.allRooms[0]
        XCTAssertEqual(after.walls[0].length,3.2,accuracy:1e-8)
        XCTAssertEqual(before.walls[0].length,3,accuracy:1e-8)
        XCTAssertEqual(after.walls[0].start,before.walls[0].start)
        XCTAssertEqual(after.walls[2],before.walls[2]);XCTAssertEqual(after.walls[3],before.walls[3])
        XCTAssertEqual(result.adjusted.fieldWallLengths,original.fieldWallLengths)
        XCTAssertTrue(LayoutMeasurementResolution.lengthConflicts(result.adjusted).isEmpty)
    }
    func testCorrectionRefusesToMoveLockedNeighbourOrUnsupportedCorner() throws {
        var original = floor()
        let walls = original.house.allRooms[0].walls
        original.fieldWallLengths?.append(.init(wallID:walls[1].id,metres:3))
        XCTAssertThrowsError(try FieldLengthCorrection.propose(original,wallID:walls[0].id))
        original.fieldWallLengths?.removeLast()
        original.house.stories[0].rooms[0].walls[1].segment.start.x += 0.02
        XCTAssertThrowsError(try FieldLengthCorrection.propose(original,wallID:walls[0].id))
    }
}
