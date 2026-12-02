import XCTest
@testable import RoomScanner

final class PlanWindowSymbolTests:XCTestCase {
    func testFrameAndGlazingStayWithinHostThicknessAndOpening() {
        let segment = Segment2D(start:.init(x:1,y:2),end:.init(x:2.737,y:2))
        for thickness in [0.05,0.115,0.365] {
            let symbol = PlanWindowSymbol(segment:segment,wallThickness:thickness)
            XCTAssertEqual(symbol.glazing.count,2)
            XCTAssertEqual(symbol.jambs.count,2)
            for point in symbol.frame+symbol.jambs.flatMap({ $0 }) {
                XCTAssertLessThanOrEqual(abs(point.y-2),thickness/2+1e-8)
                XCTAssertTrue((1...2.737).contains(point.x))
            }
            XCTAssertLessThan(symbol.glazing[0].length,segment.length)
            XCTAssertNotEqual(symbol.glazing[0],symbol.glazing[1])
        }
    }
    func testPlanOpeningClearsParapetButPreservesThreeDimensionalSolids() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let original = room,house = House(room:room),graph = HouseWallGraph(house:house)
        let window = try XCTUnwrap(room.openings.first { $0.kind == .window })
        let center = room.transform.apply(PlanOpeningPlacement.window(window,in:room,graph:graph).center)
        let model = ResolvedWallGeometry.solids(house:house,graph:graph)
        let plan = ResolvedWallGeometry.solids(house:house,graph:graph,planCut:true)
        XCTAssertTrue(model.contains { $0.bottom == 0 && Polygon2D.contains($0.footprint,center) })
        XCTAssertFalse(plan.contains { Polygon2D.contains($0.footprint,center) })
        XCTAssertEqual(room,original)
        XCTAssertTrue(SVGExporter().svg(for:house).contains("window-glazing"))
    }
}
