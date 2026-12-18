import XCTest
@testable import RoomScanner

final class ElementMeasurementEntryTests:XCTestCase {
    func testReviewTargetKeepsHeightSeparateFromWidthAndRequiresCorrectIdentity() {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Review")
        let wall = room.walls[0].id,opening = UUID()
        room.openings = [.init(id:opening,kind:.door,wallID:wall,center:.zero,width:0.9,height:2,sillHeight:0,angle:0,confidence:.high)]
        let original = room
        XCTAssertEqual(ElementMeasurementEntry.target(room:room,elementID:opening,quantity:.openingHeight),.init(quantity:.openingHeight,elementID:opening))
        XCTAssertEqual(ElementMeasurementEntry.target(room:room,elementID:opening),.init(quantity:.openingWidth,elementID:opening))
        XCTAssertEqual(ElementMeasurementEntry.target(room:room,elementID:wall),.init(quantity:.wallLength,elementID:wall))
        XCTAssertEqual(ElementMeasurementEntry.target(room:room,elementID:wall,quantity:.clearCeilingHeight),.init(quantity:.clearCeilingHeight,elementID:nil))
        XCTAssertNil(ElementMeasurementEntry.target(room:room,elementID:wall,quantity:.openingHeight).elementID)
        XCTAssertNil(ElementMeasurementEntry.target(room:room,elementID:opening,quantity:.wallLength).elementID)
        XCTAssertNil(ElementMeasurementEntry.target(room:room,elementID:UUID()).elementID)
        XCTAssertEqual(room,original)
        room.openings[0].id = wall
        XCTAssertNil(ElementMeasurementEntry.target(room:room,elementID:wall).elementID)
    }

    func testLocaleAndUnitEntryConvertToMetresWithoutPartialParsing() throws {
        let en = Locale(identifier:"en_US"),de = Locale(identifier:"de_DE")
        XCTAssertEqual(try XCTUnwrap(ElementMeasurementEntry.metres("1,25",unit:.meters,locale:de)),1.25,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(ElementMeasurementEntry.metres("1250",unit:.millimeters,locale:en)),1.25,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(ElementMeasurementEntry.metres("5",inches:"6.5",unit:.feetAndInches,locale:en)),1.6891,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(ElementMeasurementEntry.metres("",inches:"6",unit:.feetAndInches,locale:en)),0.1524,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(ElementMeasurementEntry.metres("12",unit:.inches,locale:en)),0.3048,accuracy:1e-10)
        for text in ["","12junk","12.5.2","1,000","NaN","-1","1e200"] { XCTAssertNil(ElementMeasurementEntry.metres(text,unit:.meters,locale:en),text) }
        XCTAssertNil(ElementMeasurementEntry.metres("5",inches:"12",unit:.feetAndInches,locale:en))
        XCTAssertNil(ElementMeasurementEntry.metres("5.5",inches:"2",unit:.feetAndInches,locale:en))
    }
    func testEvidenceFactoryRetainsRepeatsAndNeverChangesGeometryOrPromotesTap() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        let document = ElementMeasurement.Document(projectID:UUID()),original = floor
        let (snapshot,observation) = try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:room.walls[0].id,quantity:.wallLength,source:.manual,values:[4.01,4,3.98])
        XCTAssertEqual(snapshot.room,room);XCTAssertEqual(observation.metres,4)
        XCTAssertEqual(observation.repeats.map(\.metres),[4.01,4,3.98]);XCTAssertNil(observation.accuracyMm)
        XCTAssertEqual(floor,original);XCTAssertTrue(document.snapshots.isEmpty)
        XCTAssertThrowsError(try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:room.walls[0].id,quantity:.wallLength,source:.tap,values:[4]))
        XCTAssertThrowsError(try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:room.walls[0].id,quantity:.openingHeight,source:.laser,values:[2]))
        XCTAssertThrowsError(try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:room.walls[0].id,quantity:.wallLength,source:.laser,values:[0]))
    }
}
