import XCTest
import PDFKit
@testable import RoomScanner

final class ProjectFloorReviewTests:XCTestCase {
    private func floor(unsupported:Bool) -> ProjectLayoutRevision.Floor {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.floorOutlineSource = .wallBoundary
        if unsupported { room.walls = [room.walls[0]];room.openings = [] }
        return .init(id:UUID(),name:unsupported ? "Needs review" : "Supported",order:0,elevation:0,house:House(room:room),sources:[])
    }
    func testReviewWarningsUseStableRoomAndEdgeIdentitiesWithoutChangingAcceptedData() {
        let floor = floor(unsupported:true),original = floor
        let messages = ProjectFloorReview.messages(floor)
        XCTAssertTrue(messages.contains(where:{$0.contains("areas are provisional")}))
        XCTAssertTrue(messages.contains(where:{$0.contains(floor.house.allRooms[0].id.uuidString)}))
        XCTAssertEqual(messages,ProjectFloorReview.messages(floor))
        XCTAssertEqual(floor,original)
        XCTAssertNotNil(ProjectFloorReview.drawingNotice(floor,locale:Locale(identifier:"en")))
        XCTAssertNil(ProjectFloorReview.drawingNotice(self.floor(unsupported:false),locale:Locale(identifier:"en")))
    }
    func testActualDrawingPagesContainNoticeOnlyForProvisionalFloor() throws {
        let first = floor(unsupported:true)
        var second = floor(unsupported:false);second.order = 1;second.elevation = 3
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[first,second],unresolved:[])
        let data = try ProjectDrawingSet.pdf(revision,projectName:"House",locale:Locale(identifier:"en"),unit:.meters)
        let document = try XCTUnwrap(PDFDocument(data:data))
        XCTAssertEqual(document.pageCount,2)
        let text = try XCTUnwrap(document.page(at:0)?.string)
        XCTAssertTrue(text.contains("Provisional area"),text)
        XCTAssertFalse((document.page(at:1)?.string ?? "").contains("Provisional area"))
    }
}
