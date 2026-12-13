import XCTest
import simd
@testable import RoomScanner

final class LiveElementInspectionTests:XCTestCase {
    func testDetailsRemainForVisibleContextAndRejectOffscreenOrDistantContext() throws {
        let surface = ScanSurface(category:.wall,dimensions:.init(4,3,0),transform:.roomPlacement(x:0,y:1,z:-2))
        let element = try XCTUnwrap(LiveElementInspection.element(surface.id,in:.init(surfaces:[surface])))
        let viewport = Rect2D(minX:0,minY:0,maxX:400,maxY:800)
        XCTAssertTrue(element.remainsInView(camera:.zero,projected:[.init(x:100,y:100),.init(x:300,y:700)],viewport:viewport))
        XCTAssertTrue(element.remainsInView(camera:.zero,projected:[.init(x:-20,y:100),.init(x:20,y:700)],viewport:viewport))
        XCTAssertFalse(element.remainsInView(camera:.zero,projected:[.init(x:600,y:100),.init(x:800,y:700)],viewport:viewport))
        XCTAssertFalse(element.remainsInView(camera:.init(0,0,20),projected:[.init(x:100,y:100)],viewport:viewport))
        XCTAssertFalse(element.remainsInView(camera:.zero,projected:[],viewport:viewport))
    }
    func testRotatedFurnitureBoxWinsBeforeWallAndKeepsDimensions() throws {
        let wall = ScanSurface(category:.wall,dimensions:.init(5,3,0),transform:.roomPlacement(x:0,y:1,z:-5))
        let object = ScanObject(category:"table",dimensions:.init(2,1,1),transform:.roomPlacement(x:0,y:0.5,z:-2,yaw:0.4))
        let scan = ScanInput(surfaces:[wall],objects:[object]),before = scan
        let hit = try XCTUnwrap(LiveElementInspection.select(origin:.init(0,0.5,0),direction:.init(0,0,-1),scan:scan))
        XCTAssertEqual(hit.id,object.id);XCTAssertTrue(hit.isBox)
        XCTAssertEqual(hit.length,2);XCTAssertEqual(hit.height,1);XCTAssertEqual(hit.depth,1)
        XCTAssertEqual(hit.area,2);XCTAssertEqual(hit.edges.count,12)
        XCTAssertEqual(scan,before)
        XCTAssertNil(LiveElementInspection.select(origin:.init(0,0.5,0),direction:.init(0,0,-1),scan:scan,observed:.init(x:0,y:0.5,z:-0.4)))
    }
    func testOpeningWinsOverItsHostAndNonrectangularWallUsesObservedArea() throws {
        let t = simd_float4x4.roomPlacement(x:0,y:1,z:-3)
        let polygon:[SIMD3<Float>] = [.init(-2,-1,0),.init(2,-1,0),.init(2,0,0),.init(0,2,0),.init(-2,0,0)]
        let wall = ScanSurface(category:.wall,dimensions:.init(4,3,0),transform:t,polygonCorners:polygon)
        let door = ScanSurface(category:.door,dimensions:.init(1,2,0),transform:t,parentID:wall.id)
        let scan = ScanInput(surfaces:[wall,door])
        XCTAssertEqual(LiveElementInspection.select(origin:.init(0,1,0),direction:.init(0,0,-1),scan:scan)?.id,door.id)
        let face = try XCTUnwrap(LiveElementInspection.element(wall.id,in:scan))
        XCTAssertEqual(face.corners.count,5);XCTAssertEqual(face.area,8)
        XCTAssertNil(LiveElementInspection.select(origin:.init(1.9,2.5,0),direction:.init(0,0,-1),scan:scan))
    }
    func testMissingAmbiguousAndInvalidInputsAreNotGuessed() {
        var wall = ScanSurface(category:.wall,dimensions:.init(4,3,0),transform:.roomPlacement(x:0,y:1,z:-3))
        XCTAssertNil(LiveElementInspection.select(origin:.zero,direction:.zero,scan:.init(surfaces:[wall])))
        XCTAssertNil(LiveElementInspection.select(origin:.zero,direction:.init(0,0,-1),scan:.init(surfaces:[wall,wall])))
        wall.dimensions.x = .nan
        XCTAssertNil(LiveElementInspection.element(wall.id,in:.init(surfaces:[wall])))
    }
}
