import XCTest
import simd
@testable import RoomScanner

final class CaptureFloorSeparationTests:XCTestCase {
    private func scan(upper:Float = 3) -> ScanInput {
        let p:[Point2D] = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        var surfaces:[ScanSurface] = []
        for height in [Float(0),upper] {
            var walls = SyntheticRooms.walls(closing:p)
            for i in walls.indices { walls[i].transform.columns.3.y += height }
            surfaces += walls
            var floor = ScanSurface(category:.floor,dimensions:SIMD3(4,3,0),transform:.roomPlacement(x:0,y:height,z:0))
            floor.polygonCorners = p.map { SIMD3(Float($0.x),0,Float(-$0.y)) }
            surfaces.append(floor)
        }
        return ScanInput(surfaces:surfaces,objects:[])
    }
    func testOneContinuousSourceKeepsStackedFloorsSeparateWithoutEditingRawCapture() throws {
        let original = scan(),result = CaptureFloorSeparation.propose(original,name:"House")
        let house = try XCTUnwrap(result.house)
        XCTAssertEqual(house.stories.count,2)
        XCTAssertEqual(house.stories.map(\.floorElevation),[0,3])
        XCTAssertEqual(house.stories.map{$0.rooms.count},[1,1])
        for story in house.stories {
            XCTAssertEqual(story.rooms[0].walls.count,4)
            XCTAssertEqual(Polygon2D.area(story.rooms[0].floorPolygon),12,accuracy:1e-8)
            XCTAssertEqual(story.rooms[0].sourceCaptureID,original.id)
        }
        XCTAssertEqual(result.unresolved,[])
        XCTAssertEqual(original.surfaces.count,10)
        XCTAssertEqual(house,CaptureFloorSeparation.propose(original,name:"House").house)
    }
    func testSmallLevelChangeAndMissingUpperSupportCannotInventStoreys() {
        XCTAssertNil(CaptureFloorSeparation.propose(scan(upper:0.3),name:"Steps").house)
        var missing = scan()
        missing.surfaces.removeAll { $0.category == .wall && $0.transform.translation.y > 3 }
        XCTAssertNil(CaptureFloorSeparation.propose(missing,name:"Partial").house)
    }
    func testTallSpanningSurfaceRemainsUnassignedInsteadOfDuplicating() throws {
        var input = scan()
        let tall = SyntheticRooms.wall(from:.init(x:0,y:0),to:.init(x:0,y:3),height:6)
        input.surfaces.append(tall)
        let result = CaptureFloorSeparation.propose(input,name:"Stairwell")
        let house = try XCTUnwrap(result.house)
        XCTAssertTrue(result.unresolved.contains(tall.id))
        XCTAssertFalse(house.allRooms.flatMap(\.walls).contains(where:{$0.id == tall.id}))
        XCTAssertTrue(input.walls.contains(where:{$0.id == tall.id}))
    }
}
