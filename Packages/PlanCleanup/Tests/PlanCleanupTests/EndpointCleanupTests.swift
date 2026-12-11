import XCTest
import GeometryKit
@testable import PlanCleanup

final class EndpointCleanupTests: XCTestCase {
    private func wall(_ x: Double,_ y: Double,_ ex: Double,_ ey: Double,
                      locked: Bool = false, supported: Bool = true) -> EndpointCleanup.Wall {
        .init(id:UUID(),segment:.init(start:.init(x:x,y:y),end:.init(x:ex,y:ey)),isSupported:supported,isLocked:locked)
    }
    private func applying(_ proposal: EndpointCleanup.Proposal, to walls: [EndpointCleanup.Wall]) -> [EndpointCleanup.Wall] {
        walls.map { wall in
            var value = wall
            if let change = proposal.changes.first(where:{$0.wallID == wall.id}) { value.segment = change.after }
            return value
        }
    }
    func testToleranceIsExplicitAndInputIsUnchanged() throws {
        let walls = [wall(0.02,0,3,0),wall(0,0,0,3)]
        XCTAssertTrue(EndpointCleanup.propose(walls,settings:.init(maximumMovement:0.01)).changes.isEmpty)
        let proposal = EndpointCleanup.propose(walls,settings:.init(maximumMovement:0.03))
        XCTAssertEqual(proposal.changes.count,1)
        XCTAssertEqual(try XCTUnwrap(proposal.changes.first).after.start,.zero)
        XCTAssertEqual(walls[0].segment.start,.init(x:0.02,y:0))
        XCTAssertTrue(EndpointCleanup.propose(applying(proposal,to:walls)).changes.isEmpty)
    }
    func testLocksUnsupportedWallsAndHostedOpeningsAreRetained() {
        let support = wall(0,0,0,3)
        XCTAssertTrue(EndpointCleanup.propose([wall(0.02,0,3,0,locked:true),support]).changes.isEmpty)
        XCTAssertTrue(EndpointCleanup.propose([wall(0.02,0,3,0),wall(0,0,0,3,supported:false)]).changes.isEmpty)
        var host = wall(-0.02,0,3,0)
        host.openings = [.init(start:.init(x:-0.02,y:0),end:.init(x:0.8,y:0))]
        XCTAssertTrue(EndpointCleanup.propose([host,support]).changes.isEmpty,"A trim must not cut through the opening")
        host.openings = [.init(start:.init(x:1,y:0),end:.init(x:2,y:0))]
        let changed = applying(EndpointCleanup.propose([host,support]),to:[host,support])
        XCTAssertEqual(changed[0].segment.start,.zero)
        XCTAssertEqual(changed[0].openings,host.openings)
    }
    func testShortReturnIsNotDeletedOrShortened() throws {
        let short = wall(0.02,0,0.04,0)
        let walls = [short,wall(0,0,0,1)]
        let changed = applying(EndpointCleanup.propose(walls),to:walls)
        XCTAssertEqual(changed.count,2)
        XCTAssertEqual(changed[0].id,short.id)
        XCTAssertEqual(changed[0].segment.start,.zero)
        XCTAssertEqual(changed[0].segment.end,short.segment.end)
        XCTAssertTrue(EndpointCleanup.propose([short,wall(0.021,0,0.021,1)]).changes.isEmpty)
    }
    func testConflictingNicheParallelGapAndZeroLengthAreNotInventedRepairs() {
        let source = wall(0.02,0,3,0)
        let result = EndpointCleanup.propose([source,wall(0,0,0,3),wall(0.02,0,0.02,3)])
        XCTAssertFalse(result.changes.contains(where:{$0.wallID == source.id}))
        XCTAssertTrue(EndpointCleanup.propose([wall(0,0,1,0),wall(1.02,0,2,0)]).changes.isEmpty)
        XCTAssertTrue(EndpointCleanup.propose([wall(0,0,0,0),wall(0,0,0,1)]).changes.isEmpty)
    }
    func testRejectsInvalidAndOversizedInputsWithoutPartialChanges() {
        let walls = [wall(0.02,0,3,0),wall(0,0,0,3)]
        for tolerance in [Double.nan,.infinity,0,-0.01,0.1001] {
            XCTAssertEqual(EndpointCleanup.propose(walls,settings:.init(maximumMovement:tolerance)).issues,[.invalidSettings])
        }
        XCTAssertEqual(EndpointCleanup.propose([walls[0],walls[0]]).issues,[.invalidGeometry])
        XCTAssertEqual(EndpointCleanup.propose([wall(.nan,0,1,0)]).issues,[.invalidGeometry])
        var invalid = walls;invalid[0].openings = [.init(start:.zero,end:.init(x:.infinity,y:0))]
        XCTAssertEqual(EndpointCleanup.propose(invalid).issues,[.invalidGeometry])
        XCTAssertEqual(EndpointCleanup.propose((0...1000).map {_ in wall(0,0,1,0)}).issues,[.tooManyWalls])
    }
    func testSeededAngledJunctionsRetainAnglesOrderIndependenceAndIdempotency() throws {
        // Explicit synthetic corpus: no claims about physical scanner errors.
        var seed: UInt64 = 0xDEC112026
        func next() -> Double { seed = seed &* 6364136223846793005 &+ 1;return Double(seed >> 11)/Double(UInt64.max >> 11) }
        for _ in 0..<64 {
            let rotation = next()*2*Double.pi,offset = Point2D(x:next()*20-10,y:next()*20-10)
            let transform = Transform2D(translation:offset,rotation:rotation)
            let angle = (25+next()*125)*Double.pi/180
            var walls = [wall(0.02,0,3,0),wall(0,0,3*cos(angle),3*sin(angle))]
            walls = walls.map { wall in var result = wall;result.segment = .init(start:transform.apply(wall.segment.start),end:transform.apply(wall.segment.end));return result }
            let proposal = EndpointCleanup.propose(walls)
            XCTAssertEqual(proposal.changes,EndpointCleanup.propose(walls.reversed()).changes)
            let result = applying(proposal,to:walls)
            XCTAssertEqual(result[0].segment.start.x,offset.x,accuracy:1e-8)
            XCTAssertEqual(result[0].segment.start.y,offset.y,accuracy:1e-8)
            XCTAssertEqual(result[0].segment.direction.x,walls[0].segment.direction.x,accuracy:1e-8)
            XCTAssertEqual(result[0].segment.direction.y,walls[0].segment.direction.y,accuracy:1e-8)
            XCTAssertTrue(EndpointCleanup.propose(result).changes.isEmpty)
        }
    }
}
