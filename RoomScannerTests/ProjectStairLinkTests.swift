import XCTest
@testable import RoomScanner
final class ProjectStairLinkTests:XCTestCase {
    func testFlightMustMeetBothLandingsInPlanAndElevation() throws {
        func footprint(_ bottom:Double,_ top:Double) -> [Point2D] {
            [.init(x:0,y:bottom),.init(x:1,y:bottom),.init(x:1,y:top),.init(x:0,y:top)]
        }
        let lowerLanding = ArchitecturalFeature(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:footprint(-1,0),bottomAboveFloor:0,topAboveFloor:0,sourceElementIDs:[])
        let upperLanding = ArchitecturalFeature(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:footprint(3,4),bottomAboveFloor:0,topAboveFloor:0,sourceElementIDs:[])
        let flight = ArchitecturalFeature(id:UUID(),kind:.stairFlight,source:.manuallyConfirmed,footprint:footprint(0,3),bottomAboveFloor:0,topAboveFloor:2.8,sourceElementIDs:[])
        let lower = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"Ground",stories:[]),sources:[],architecturalFeatures:[lowerLanding,flight])
        let upper = ProjectLayoutRevision.Floor(id:UUID(),name:"First",order:1,elevation:2.8,house:House(name:"First",stories:[]),sources:[],architecturalFeatures:[upperLanding])
        let link = ProjectStairLink(id:UUID(),lowerFloorID:lower.id,upperFloorID:upper.id,lowerLandingID:lowerLanding.id,upperLandingID:upperLanding.id,flightID:flight.id)
        XCTAssertNoThrow(try link.validate(floors:[lower,upper]))
        var displaced = upper
        displaced.architecturalFeatures?[0].footprint = upperLanding.footprint.map { $0+Point2D(x:5,y:0) }
        XCTAssertThrowsError(try link.validate(floors:[lower,displaced]))
        var wrongHeight = upper;wrongHeight.elevation = 3.5
        XCTAssertThrowsError(try link.validate(floors:[lower,wrongHeight]))
        XCTAssertEqual(upper.architecturalFeatures?[0],upperLanding)
    }
    func testLandingsRetainFloorIdentityAndUnknownElevation() throws {
        func floor(_ order:Int)->ProjectLayoutRevision.Floor {
            .init(id:UUID(),name:"Floor \(order)",order:order,elevation:nil,house:House(name:"Floor",stories:[]),sources:[],architecturalFeatures:[.init(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:[],sourceElementIDs:[])])
        }
        let lower = floor(0),upper = floor(1)
        let link = ProjectStairLink(id:UUID(),lowerFloorID:lower.id,upperFloorID:upper.id,lowerLandingID:try XCTUnwrap(lower.architecturalFeatures?.first?.id),upperLandingID:try XCTUnwrap(upper.architecturalFeatures?.first?.id))
        XCTAssertNoThrow(try link.validate(floors:[lower,upper]))
        XCTAssertNil(lower.elevation);XCTAssertNil(upper.elevation)
        var invalid = link;invalid.upperFloorID = lower.id
        XCTAssertThrowsError(try invalid.validate(floors:[lower,upper]))
    }
}
