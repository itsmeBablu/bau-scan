import XCTest
@testable import RoomScanner

final class ProjectLayoutDraftTests:XCTestCase {
    func testCaptureDraftSurvivesReopenIsIdempotentAndDoesNotAcceptItself() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),id = UUID()
        defer { try? FileManager.default.removeItem(at:root) }
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let house = House(room:room),reference = ProjectReference(kind:.house,itemID:house.id,library:"local")
        try ProjectLayoutDraftStore.propose(house:house,reference:reference,root:root,projectID:id)
        let original = try ProjectLayoutDraftStore.read(root:root,projectID:id)
        XCTAssertEqual(original.count,1)
        XCTAssertEqual(original.first?.house.allRooms,[room])
        try ProjectLayoutDraftStore.propose(house:house,reference:reference,root:root,projectID:id)
        XCTAssertEqual(try ProjectLayoutDraftStore.read(root:root,projectID:id),original)
        XCTAssertNil(try ProjectLayoutStore.read(root:root,projectID:id))
    }
    func testIndependentSourcesAndStoreysRemainSeparateWithoutAssumingAlignment() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),id = UUID()
        defer { try? FileManager.default.removeItem(at:root) }
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let house = House(id:UUID(),name:"Survey",stories:[.init(index:0,rooms:[room],floorElevation:0),.init(index:1,rooms:[room],floorElevation:3)])
        try ProjectLayoutDraftStore.propose(house:house,reference:.init(kind:.house,itemID:house.id,library:"local"),root:root,projectID:id)
        let second = House(room:room)
        try ProjectLayoutDraftStore.propose(house:second,reference:.init(kind:.room,itemID:second.id,library:"local"),root:root,projectID:id)
        let floors = try ProjectLayoutDraftStore.read(root:root,projectID:id)
        XCTAssertEqual(floors.count,3)
        XCTAssertEqual(floors.prefix(2).map(\.elevation),[0,3])
        XCTAssertTrue(floors.allSatisfy { $0.sources.count == 1 })
    }
    func testTransferLocalizationPreservesGeometryAndSenderMetadata() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let source = ProjectReference(kind:.house,itemID:UUID(),library:"icloud")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[source])
        let original = ProjectLayoutRevision(projectID:UUID(),revision:4,floors:[floor],unresolved:[])
        let copy = try ProjectLayoutTransfer.localize(original)
        XCTAssertEqual(copy.floors[0].sources[0].library,"local")
        XCTAssertEqual(original.floors[0].sources[0].library,"icloud")
        XCTAssertEqual(copy.floors[0].house,original.floors[0].house)
        XCTAssertEqual(copy.floors[0].id,floor.id)
        XCTAssertEqual(copy.revision,4)
    }
    func testTransferRejectsCloudAndLocalSourceCollisionWithoutEditingSender() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let item = UUID(),cloud = ProjectReference(kind:.house,itemID:item,library:"icloud"),local = ProjectReference(kind:.house,itemID:item,library:"local")
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[cloud,local])
        let original = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        XCTAssertThrowsError(try ProjectLayoutTransfer.localize(original))
        XCTAssertEqual(original.floors[0].sources,[cloud,local])
    }
}
