import XCTest
@testable import RoomScanner

final class LibraryItemOperationTests:XCTestCase {
    @MainActor func testNativeRenameAndExportAdaptersKeepRoomAndHouseIdentityAndSourceURLs() throws {
        let location = StorageLocation.temporary()
        defer { try? FileManager.default.removeItem(at:location.documentsURL) }
        let store = RoomStore(location:location,allowsCloud:false)
        store.reload()
        let scan = SyntheticRooms.rectangularRoom().scan
        let plan = FloorPlanBuilder().build(from:scan,name:"Room")
        let room = try store.save(RoomPackage(record:RoomRecord(plan:plan),plan:plan,scan:scan))
        let structure = SyntheticRooms.twoRoomApartment()
        let house = try HouseBuilder().build(from:structure,name:"House")
        let rooms = house.allRooms.map { plan in RoomPackage(record:RoomRecord(plan:plan),plan:plan,scan:structure.rooms.first { $0.id == plan.id }) }
        let savedHouse = try store.saveHouse(HousePackage(record:HouseRecord(house:house),house:house,structure:structure,rooms:rooms))
        try store.rename(.room(room),to:"Room updated")
        try store.rename(.house(savedHouse),to:"House updated")
        let currentRoom = try XCTUnwrap(store.records.first { $0.id == room.id })
        let currentHouse = try XCTUnwrap(store.houseRecords.first { $0.id == savedHouse.id })
        let roomSubject = try store.exportSubject(for:.room(currentRoom))
        let houseSubject = try store.exportSubject(for:.house(currentHouse))
        XCTAssertEqual(roomSubject.id,room.id); XCTAssertEqual(roomSubject.kind,.room)
        XCTAssertEqual(houseSubject.id,savedHouse.id); XCTAssertEqual(houseSubject.kind,.house)
        XCTAssertEqual(roomSubject.name,"Room updated"); XCTAssertEqual(houseSubject.name,"House updated")
        XCTAssertEqual(roomSubject.sourcePackageURL,store.packageURL(for:room))
        XCTAssertEqual(houseSubject.sourcePackageURL,store.packageURL(for:savedHouse))
        XCTAssertEqual(try RoomPackage.readScan(from:store.packageURL(for:room)),scan)
        XCTAssertEqual(try HousePackage.readStructure(from:store.packageURL(for:savedHouse)),structure)
    }
}

extension LibraryItemOperationTests {
    @MainActor func testLibraryHouseExportUsesAcceptedThicknessWithoutChangingSourcePlan() throws {
        let location = StorageLocation.temporary()
        defer { try? FileManager.default.removeItem(at:location.documentsURL) }
        let store = RoomStore(location:location,allowsCloud:false)
        let structure = SyntheticRooms.twoRoomApartment()
        let house = try HouseBuilder().build(from:structure,name:"Accepted wall values")
        let record = try store.saveHouse(HousePackage(record:HouseRecord(house:house),house:house,structure:structure,rooms:[]))
        let url = store.packageURL(for:record)
        let original = try Data(contentsOf:url.appendingPathComponent(FileLayout.HousePackageFile.house))
        let room = try XCTUnwrap(house.allRooms.first),wall = try XCTUnwrap(room.walls.first)
        let value = SharedWallMeasurement(roomIDs:[room.id],wallIDs:[wall.id],thickness:0.24,source:.manuallyVerified,locked:true)
        let floor = ProjectLayoutRevision.Floor(id:house.id,name:house.name,order:0,elevation:0,house:house,sources:[],wallMeasurements:[value])
        try ProjectLayoutStore.apply(.init(projectID:house.id,revision:1,floors:[floor],unresolved:[]),expectedRevision:nil,root:url)
        let subject = try store.exportSubject(for:.house(record))
        let exportedWall = subject.house.allRooms.first(where:{$0.id == room.id})?.walls.first(where:{$0.id == wall.id})
        XCTAssertEqual(exportedWall?.thickness,0.24)
        XCTAssertEqual(exportedWall?.thicknessProvenance,.manuallyVerified)
        let output = try ExportService().export(subject,format:.json,to:location.documentsURL.appendingPathComponent("TestExports"))
        let decoded = try RoomPackage.decoder.decode(House.self,from:Data(contentsOf:output))
        XCTAssertEqual(decoded.allRooms.first(where:{$0.id == room.id})?.walls.first(where:{$0.id == wall.id})?.thickness,0.24)
        XCTAssertEqual(try Data(contentsOf:url.appendingPathComponent(FileLayout.HousePackageFile.house)),original)
    }
}
