import XCTest
@testable import RoomScanner

final class PolygonFootprintContainmentTests:XCTestCase {
    private let host:[Point2D] = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:4),.init(x:2.5,y:4),.init(x:2.5,y:1.5),.init(x:1.5,y:1.5),.init(x:1.5,y:4),.init(x:0,y:4)]
    func testNotchCrossingIsRejectedAlthoughAllCornersAreInside() {
        let opening:[Point2D] = [.init(x:1,y:1),.init(x:3,y:1),.init(x:3,y:3),.init(x:1,y:3)]
        XCTAssertTrue(opening.allSatisfy { Polygon2D.contains(host,$0) })
        XCTAssertFalse(PolygonFootprintContainment.contains(opening,in:host))
        XCTAssertFalse(PolygonFootprintContainment.contains(Array(opening.reversed()),in:Array(host.reversed())))
        // A narrow notch avoids the ordinary edge midpoint as well as corners.
        let narrow = host.map { Point2D(x:$0.x == 2.5 ? 2.8 : $0.x == 1.5 ? 2.7 : $0.x,y:$0.y) }
        XCTAssertFalse(PolygonFootprintContainment.contains(opening,in:narrow))
    }
    func testBoundaryContactAndConcaveHostArmRemainValid() {
        let opening:[Point2D] = [.init(x:0,y:1),.init(x:1.5,y:1),.init(x:1.5,y:3),.init(x:0,y:3)]
        XCTAssertTrue(PolygonFootprintContainment.contains(opening,in:host))
        XCTAssertTrue(PolygonFootprintContainment.contains(Array(opening.reversed()),in:Array(host.reversed())))
        XCTAssertFalse(PolygonFootprintContainment.contains(opening,in:host,tolerance:.nan))
        XCTAssertFalse(PolygonFootprintContainment.contains([.zero,.zero,.zero],in:host))
    }
    func testInclinedOpeningRejectsHostNotchBeforeAnyExportCut() throws {
        func point(_ p:Point2D) -> TechnicalPoint3 { .init(x:p.x,y:1+p.y/sqrt(2),z:p.y/sqrt(2)) }
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:host.map(point),inferred:false)
        var opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[Point2D(x:1,y:1),.init(x:3,y:1),.init(x:3,y:3),.init(x:1,y:3)].map(point),confirmed:true)
        XCTAssertThrowsError(try opening.measure(host:face))
        XCTAssertThrowsError(try EnvelopeOpeningCuts.polygons(face:face,openings:[opening]))
        opening.corners = [Point2D(x:0.2,y:1),.init(x:1.2,y:1),.init(x:1.2,y:3),.init(x:0.2,y:3)].map(point)
        let measurement = try opening.measure(host:face)
        XCTAssertEqual(measurement.width,1,accuracy:1e-8)
        XCTAssertEqual(measurement.height,2,accuracy:1e-8)
    }
}
