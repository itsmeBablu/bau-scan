import XCTest
@testable import RoomScanner
final class ProjectStairLinkTests:XCTestCase {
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
