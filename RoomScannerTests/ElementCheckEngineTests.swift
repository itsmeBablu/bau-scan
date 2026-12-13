import XCTest
@testable import RoomScanner

final class ElementCheckEngineTests:XCTestCase {
    func testOpeningHostReviewDistinguishesAlignedMissingAndUnsupportedJambs() {
        var value = floor()
        let wall = value.house.allRooms[0].walls[0]
        let opening = Opening(id:UUID(),kind:.door,wallID:wall.id,center:.init(x:1,y:0),width:0.8,height:2,sillHeight:0,angle:0,confidence:.high)
        value.house.stories[0].rooms[0].openings = [opening]
        XCTAssertFalse(ElementCheckEngine.flags(value).contains {$0.reason == .openingHost})
        let before = value
        for invalid in 0..<4 {
            var changed = value
            switch invalid {
            case 0:changed.house.stories[0].rooms[0].openings[0].wallID = nil
            case 1:changed.house.stories[0].rooms[0].openings[0].center.y = 0.1
            case 2:changed.house.stories[0].rooms[0].openings[0].angle = .pi/2
            default:changed.house.stories[0].rooms[0].openings[0].center.x = 2.9
            }
            let flag = ElementCheckEngine.flags(changed).first {$0.reason == .openingHost}
            XCTAssertEqual(flag?.elementID,opening.id)
            XCTAssertEqual(flag?.roomID,value.house.allRooms[0].id)
        }
        XCTAssertEqual(value,before)
    }
    private func floor() -> ProjectLayoutRevision.Floor {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let p:[Point2D] = [.zero,.init(x:3,y:0),.init(x:3,y:3),.init(x:0,y:3)]
        room.floorPolygon = p;room.floorOutlineSource = .wallBoundary;room.openings = []
        room.ceilingHeight = 2.5...2.5
        room.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high) }
        return .init(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
    }
    func testClosedSupportedRoomHasNoFlagsAndReviewIsReadOnly() {
        let value = floor(),original = value
        XCTAssertTrue(ElementCheckEngine.flags(value).isEmpty)
        XCTAssertEqual(value,original)
    }
    func testLowConfidenceGapAndOpeningRangeFlagsKeepExactSavedIDs() {
        var value = floor()
        let wallID = value.house.stories[0].rooms[0].walls[0].id
        value.house.stories[0].rooms[0].walls[0].confidence = .low
        value.house.stories[0].rooms[0].walls[0].segment.start.x = 0.3
        let opening = Opening(id:UUID(),kind:.door,wallID:wallID,center:.init(x:1,y:0),width:0.1,height:0.5,sillHeight:0,angle:0,confidence:.low)
        value.house.stories[0].rooms[0].openings = [opening]
        let original = value,flags = ElementCheckEngine.flags(value)
        XCTAssertTrue(flags.contains {$0.reason == .unclosed && $0.elementID == wallID})
        XCTAssertTrue(flags.contains {$0.reason == .lowConfidence && $0.elementID == wallID})
        XCTAssertTrue(flags.contains {$0.reason == .openingWidth && $0.elementID == opening.id && $0.wallIDs == [wallID]})
        XCTAssertTrue(flags.contains {$0.reason == .openingHeight && $0.elementID == opening.id})
        XCTAssertEqual(value,original)
        XCTAssertEqual(flags,ElementCheckEngine.flags(value))
    }
    func testConfigurableRangesInvalidRangesAndBudgetFailExplicitly() {
        var value = floor(),settings = ElementCheckEngine.Settings()
        settings.ceilingHeight.maximum = 2
        XCTAssertTrue(ElementCheckEngine.flags(value,settings:settings).contains {$0.reason == .heightSurrogate})
        settings.doorWidth.minimum = .nan
        XCTAssertEqual(ElementCheckEngine.flags(value,settings:settings).map(\.reason),[.configuration])
        value.house.stories[0].rooms[0].walls = Array(repeating:value.house.allRooms[0].walls[0],count:501)
        XCTAssertEqual(ElementCheckEngine.flags(value).map(\.reason),[.capacity])
    }
    func testGenericOpeningDoesNotAcquireDoorWindowRangesAndLocksSurviveRoundTrip() throws {
        var value = floor()
        let wall = value.house.allRooms[0].walls[0]
        value.fieldWallLengths = [.init(wallID:wall.id,metres:3.2)]
        value.house.stories[0].rooms[0].openings = [.init(id:UUID(),kind:.opening,wallID:wall.id,center:.init(x:1,y:0),width:0.1,height:0.1,sillHeight:0,angle:0,confidence:.high)]
        let restored = try JSONDecoder().decode(ProjectLayoutRevision.Floor.self,from:JSONEncoder().encode(value))
        XCTAssertEqual(ElementCheckEngine.flags(value),ElementCheckEngine.flags(restored))
        XCTAssertFalse(ElementCheckEngine.flags(restored).contains {$0.reason == .openingWidth || $0.reason == .openingHeight})
        XCTAssertEqual(restored.fieldWallLengths,value.fieldWallLengths)
        XCTAssertTrue(LayoutMeasurementResolution.lockedWalls(restored).contains(wall.id))
        XCTAssertEqual(LayoutMeasurementResolution.adjusting(restored).house.allRooms[0].walls[0],wall)
    }
    func testRegistrationUsesRetainedCorrespondencesAndConfigurableResidualThreshold() throws {
        var value = floor()
        let points:[Point2D] = [.zero,.init(x:3,y:0),.init(x:3,y:3),.init(x:0,y:3)]
        let matches = points.enumerated().map { index,point in
            RoomFeatureAlignment.Match(local:point,floor:point+Point2D(x:index%2 == 0 ? 0.02 : -0.02,y:0))
        }
        let solved = try RoomFeatureAlignment.solve(matches)
        value.roomRegistrations = [.init(source:.init(kind:.room,itemID:UUID(),library:"local"),roomIDs:[value.house.allRooms[0].id],matches:matches,transform:solved.transform,maximumResidual:solved.maximumResidual)]
        XCTAssertFalse(ElementCheckEngine.flags(value).contains {$0.reason == .registration})
        var settings = ElementCheckEngine.Settings();settings.registrationResidual = 0.001
        let flag = try XCTUnwrap(ElementCheckEngine.flags(value,settings:settings).first {$0.reason == .registration})
        XCTAssertEqual(try XCTUnwrap(flag.value),solved.maximumResidual,accuracy:1e-10)
        XCTAssertEqual(flag.roomID,value.house.allRooms[0].id)
    }
}
