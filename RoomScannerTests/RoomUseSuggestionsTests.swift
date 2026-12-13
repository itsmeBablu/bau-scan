import XCTest
@testable import RoomScanner

final class RoomUseSuggestionsTests:XCTestCase {
    private func room(_ categories:[String]) -> FloorPlan {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.objects = categories.map { .init(id:UUID(),category:$0,center:.zero,size:.init(width:1,depth:1),height:1,angle:0,confidence:.high) }
        return room
    }
    func testCommercialSuggestionsRetainAmbiguityAndNeverRenameOrSplit() {
        let room = room(["table","chair","chair","chair","chair"]),original = room
        let proposals = RoomUseSuggestions.suggest(room)
        XCTAssertEqual(Set(proposals.map(\.use)),[.office,.meeting])
        XCTAssertTrue(proposals.allSatisfy {$0.evidenceIDs.count == 5})
        XCTAssertEqual(room,original)
        XCTAssertEqual(proposals,RoomUseSuggestions.suggest(room))
    }
    func testDomesticAndWeakObservationsDoNotBecomeCommercialOffices() {
        XCTAssertFalse(RoomUseSuggestions.suggest(room(["bed","table","chair"])).contains {$0.use == .office})
        var weak = room(["table","chair"]);weak.objects[1].confidence = .low
        XCTAssertTrue(RoomUseSuggestions.suggest(weak).isEmpty)
        XCTAssertTrue(RoomUseSuggestions.suggest(room([])).isEmpty)
    }
    func testSanitaryAndClassroomEvidenceProduceReviewableUses() {
        XCTAssertEqual(RoomUseSuggestions.suggest(room(["toilet","sink"])).map(\.use),[.restroom])
        let classroom = room(Array(repeating:"table",count:3)+Array(repeating:"chair",count:10))
        XCTAssertTrue(RoomUseSuggestions.suggest(classroom).contains {$0.use == .classroom})
    }
}
