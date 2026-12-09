import XCTest
@testable import RoomScanner
final class DXFFloorElevationTests:XCTestCase {
    func testOnlyEntityCoordinatesAreTranslated() throws {
        let source = "0\nSECTION\n2\nHEADER\n30\n0\n0\nENDSEC\n0\nSECTION\n2\nENTITIES\n0\nLINE\n30\n0\n31\n1\n0\nENDSEC\n0\nEOF\n"
        let result = try DXFFloorElevation.applying(3,to:source)
        XCTAssertTrue(result.contains("HEADER\n30\n0\n"))
        XCTAssertTrue(result.contains("LINE\n30\n3.000000000\n31\n4.000000000"))
        XCTAssertEqual(try DXFFloorElevation.applying(nil,to:source),source)
        XCTAssertThrowsError(try DXFFloorElevation.applying(.nan,to:source))
    }
}
