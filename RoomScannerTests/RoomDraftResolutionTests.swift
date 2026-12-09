import XCTest
@testable import RoomScanner

final class RoomDraftResolutionTests:XCTestCase {
    private func room(_ id:UUID,partial:Bool,raw:String) -> PersistedRoom {
        var scan = SyntheticRooms.rectangularRoom().scan;scan.id = id
        return .init(scan:scan,raw:Data(raw.utf8),partial:partial)
    }
    func testSeveralDistinctFinishedRoomsAndANewerPartialRoomSurviveRecovery() throws {
        let a = UUID(),b = UUID(),c = UUID()
        let partialA = room(a,partial:true,raw:"partial A"),partialC = room(c,partial:true,raw:"new partial C")
        let finalA = room(a,partial:false,raw:"final A"),finalB = room(b,partial:false,raw:"final B")
        let result = try RoomDraftResolution.merging(snapshots:[partialA,partialC],finalized:[finalA,finalB])
        XCTAssertEqual(Set(result.map { $0.scan.id }),[a,b,c])
        XCTAssertEqual(result.first(where:{$0.scan.id == a})?.raw,finalA.raw)
        XCTAssertEqual(result.first(where:{$0.scan.id == c})?.raw,partialC.raw)
        XCTAssertTrue(result.first(where:{$0.scan.id == c})?.partial == true)
        XCTAssertEqual(try RoomDraftResolution.merging(snapshots:[partialC,partialA],finalized:[finalB,finalA]).map { $0.scan.id },result.map { $0.scan.id })
        XCTAssertEqual(partialA.raw,Data("partial A".utf8))
    }
    func testACompleteSavedCheckpointIsNotRewrittenByReprocessing() throws {
        let id = UUID(),saved = room(id,partial:false,raw:"durable complete geometry")
        let reprocessed = room(id,partial:false,raw:"freshly reprocessed geometry")
        let result = try RoomDraftResolution.merging(snapshots:[saved],finalized:[reprocessed])
        XCTAssertEqual(result.count,1);XCTAssertEqual(result[0].raw,saved.raw)
        XCTAssertEqual(result[0].scan,saved.scan)
    }
    func testDuplicateFinalIdentitiesAreAmbiguousEvenWhenInputOrderChanges() {
        let id = UUID(),a = room(id,partial:false,raw:"A"),b = room(id,partial:false,raw:"B")
        XCTAssertThrowsError(try RoomDraftResolution.merging(snapshots:[],finalized:[a,b]))
        XCTAssertThrowsError(try RoomDraftResolution.merging(snapshots:[],finalized:[b,a]))
        XCTAssertThrowsError(try RoomDraftResolution.merging(snapshots:[a,b],finalized:[]))
        XCTAssertThrowsError(try RoomDraftResolution.merging(snapshots:[],finalized:[room(UUID(),partial:true,raw:"not final")]))
    }
    func testPartialThumbnailIsRetainedWhenFinalProcessingHasNone() throws {
        let id = UUID();var partial = room(id,partial:true,raw:"partial")
        partial.thumbnail = Data([1,2,3])
        let result = try RoomDraftResolution.merging(snapshots:[partial],finalized:[room(id,partial:false,raw:"final")])
        XCTAssertEqual(result[0].thumbnail,partial.thumbnail)
        XCTAssertFalse(result[0].partial)
    }
}
