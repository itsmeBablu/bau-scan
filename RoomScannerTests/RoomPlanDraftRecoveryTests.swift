#if os(iOS) && canImport(RoomPlan)
import XCTest
@testable import RoomScanner

final class RoomPlanDraftRecoveryTests:XCTestCase {
    func testMissingOpaqueResultKeepsTheExistingCheckpoint() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = ScanSessionStore(root:root)
        let session = try await store.create(kind:.house,projectID:nil)
        let snapshot = PersistedRoom(scan:SyntheticRooms.rectangularRoom().scan,raw:Data(),partial:true)
        let recovered = try await RoomPlanDraftRecovery.rooms(sessionID:session.id,store:store,snapshots:[snapshot])
        XCTAssertEqual(recovered.count,1)
        XCTAssertEqual(recovered[0].scan.id,snapshot.scan.id)
        XCTAssertTrue(recovered[0].partial)
    }
    func testMalformedOpaqueResultFailsWithoutDeletingOrReplacingOriginals() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = ScanSessionStore(root:root)
        let session = try await store.create(kind:.house,projectID:nil)
        let key = "roomplan-final-"+UUID().uuidString,raw = Data("not JSON".utf8)
        try await store.writeLatest(session.id,key:key,data:raw)
        do {
            _ = try await RoomPlanDraftRecovery.rooms(sessionID:session.id,store:store,snapshots:[])
            XCTFail("Invalid opaque data must not be treated as a successful recovered scan")
        } catch { }
        let remaining = try await store.latestValues(session.id,prefix:"roomplan-final-")
        XCTAssertEqual(remaining.count,1)
        XCTAssertEqual(remaining[0].data,raw)
    }
    func testMultipleMalformedResultsAreKeptWithoutPartialSuccessfulRecovery() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = ScanSessionStore(root:root)
        let session = try await store.create(kind:.house,projectID:nil)
        for _ in 0..<2 {
            try await store.writeLatest(session.id,key:"roomplan-final-"+UUID().uuidString,data:Data("{}".utf8))
        }
        do {
            _ = try await RoomPlanDraftRecovery.rooms(sessionID:session.id,store:store,snapshots:[])
            XCTFail("Malformed final results must remain available for review")
        } catch { }
        let remaining = try await store.latestValues(session.id,prefix:"roomplan-final-")
        XCTAssertEqual(remaining.count,2)
    }
}
#endif
