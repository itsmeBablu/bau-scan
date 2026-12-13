import XCTest
@testable import RoomScanner

final class EnvelopeFaceProjectionTests:XCTestCase {
    func testSpatialCornerDragPreservesOtherWorldAxesAcrossViews() throws {
        let start = TechnicalPoint3(x:4,y:3,z:-2)
        for yaw in [-Double.pi/4,Double.pi/4,3*Double.pi/4] {
            let projection = EnvelopeCornerProjection(yaw:yaw,pitch:.pi/6)
            for axis in EnvelopeCornerProjection.Axis.allCases {
                var target = start
                switch axis { case .x:target.x += 0.4;case .y:target.y += 0.4;case .z:target.z += 0.4 }
                let delta = projection.project(target)-projection.project(start)
                let moved = try XCTUnwrap(projection.moved(start,by:delta,along:axis))
                XCTAssertLessThan(moved.distance(to:target),1e-10)
            }
        }
        let endOn = EnvelopeCornerProjection(yaw:0,pitch:0)
        XCTAssertNil(endOn.moved(start,by:.init(x:1,y:0),along:.z))
        XCTAssertNil(endOn.moved(start,by:.init(x:.nan,y:0),along:.x))
        XCTAssertNil(endOn.moved(start,by:.init(x:51,y:0),along:.x))
        XCTAssertNil(EnvelopeCornerProjection(yaw:.nan,pitch:0).moved(start,by:.zero,along:.x))
        XCTAssertEqual(start,.init(x:4,y:3,z:-2))
    }
    func testInclinedAsymmetricFaceRoundTripPreservesMetresAndElevation() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:2,y:1,z:3),.init(x:6,y:1,z:3),.init(x:6,y:3,z:5),.init(x:2,y:3,z:5)],inferred:false)
        let projection = try XCTUnwrap(EnvelopeFaceProjection(face))
        for point in face.vertices {
            XCTAssertLessThan(try XCTUnwrap(projection.unproject(projection.project(point))).distance(to:point),1e-8)
        }
        XCTAssertEqual(projection.project(face.vertices[1]).distance(to:projection.project(face.vertices[0])),4,accuracy:1e-8)
        let edited = try XCTUnwrap(projection.unproject(.init(x:1,y:1)))
        XCTAssertEqual(abs(edited.y-edited.z+2),0,accuracy:1e-8)
        XCTAssertNil(projection.unproject(.init(x:.nan,y:0)))
    }
}
