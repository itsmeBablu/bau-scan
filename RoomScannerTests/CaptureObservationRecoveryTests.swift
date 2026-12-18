import XCTest
import simd
@testable import RoomScanner

final class CaptureObservationRecoveryTests:XCTestCase {
    func testLoadedRecoveryCannotDuplicateFinalCapturedAperture() throws {
        let (original,snapshots) = fixture()
        let report = CaptureObservationRecovery.recover(original,snapshots:snapshots).1
        var retained = try XCTUnwrap(report.surfaces.first {$0.surface.category == .door}).surface
        retained.id = UUID()
        var final = original;final.rooms[0].surfaces.append(retained)
        let before = final
        XCTAssertThrowsError(try CaptureObservationRecovery.applying(report,to:final))
        XCTAssertEqual(final,before)
        XCTAssertTrue(CaptureObservationRecovery.recover(final,snapshots:snapshots).1.surfaces.isEmpty)
    }
    func testPrivateRetainedObservationReplay() throws {
        guard let path = ProcessInfo.processInfo.environment["DWALK_OBSERVATION_REPLAY"] else {
            throw XCTSkip("Retained native observation fixture absent; no native recovery acceptance")
        }
        let root = URL(fileURLWithPath:path)
        let source = root.appendingPathComponent("current/structure.json")
        let bytes = try Data(contentsOf:source)
        let original = try JSONDecoder().decode(StructureInput.self,from:bytes)
        let files = try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("checkpoints"),includingPropertiesForKeys:nil).filter {$0.pathExtension == "json"}
        let snapshots = try files.map { url -> PersistedRoom in
            let latest = try JSONDecoder().decode(ScanSessionStore.LatestValue.self,from:Data(contentsOf:url))
            return try JSONDecoder().decode(PersistedRoom.self,from:latest.data)
        }.filter(\.partial).map(\.scan)
        XCTAssertGreaterThanOrEqual(snapshots.count,3)
        let (planning,report) = CaptureObservationRecovery.recover(original,snapshots:snapshots)
        XCTAssertEqual(try CaptureObservationRecovery.applying(report,to:original),planning)
        XCTAssertEqual(CaptureObservationRecovery.recover(original,snapshots:snapshots.reversed()).1,report)
        XCTAssertEqual(report.surfaces.filter {$0.surface.category == .wall}.count,2)
        XCTAssertEqual(report.surfaces.filter {$0.surface.category == .door}.count,2)
        XCTAssertEqual(try HouseBuilder().build(from:planning,name:"Replay").allRooms.count,4)
        XCTAssertEqual(try Data(contentsOf:source),bytes)
    }
    @MainActor func testPrivateLaterBedroomExtentRecovery() throws {
        guard let path = ProcessInfo.processInfo.environment["DWALK_LATER_OBSERVATION_REPLAY"] else {
            throw XCTSkip("Later native capture fixture absent; no bedroom recovery acceptance")
        }
        let root = URL(fileURLWithPath:path),source = root.appendingPathComponent("current/structure.json")
        let bytes = try Data(contentsOf:source)
        let original = try JSONDecoder().decode(StructureInput.self,from:bytes)
        let files = try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("checkpoints"),includingPropertiesForKeys:nil).filter {$0.pathExtension == "json"}
        let snapshots = try files.map { url -> PersistedRoom in
            let latest = try JSONDecoder().decode(ScanSessionStore.LatestValue.self,from:Data(contentsOf:url))
            return try JSONDecoder().decode(PersistedRoom.self,from:latest.data)
        }.filter(\.partial).map(\.scan)
        let (planning,report) = CaptureObservationRecovery.recover(original,snapshots:snapshots)
        XCTAssertFalse(report.surfaces.isEmpty)
        XCTAssertEqual(try CaptureObservationRecovery.applying(report,to:original),planning)
        let rooms = try HouseBuilder().build(from:planning,name:"Replay").allRooms
        let bedroom = try XCTUnwrap(rooms.first {$0.name == "Bedroom"})
        let living = try XCTUnwrap(rooms.first {$0.name == "Living room / Kitchen"})
        XCTAssertEqual(Polygon2D.area(bedroom.floorPolygon),14.84,accuracy:0.1)
        XCTAssertEqual(Polygon2D.area(living.floorPolygon),22.12,accuracy:0.1)
        // Exercise the real saved-library path, starting with the merged plan.
        let location = StorageLocation.temporary()
        defer { try? FileManager.default.removeItem(at:location.documentsURL) }
        let store = RoomStore(location:location,allowsCloud:false);store.reload()
        let package = try HousePackage.assemble(structure:original,name:"Replay",capturedStructureData:nil,usdzData:nil)
        try store.saveHouse(package)
        let url = store.packageURL(for:package.record)
        try HouseCaptureObservationStore.retain(report,expected:original,in:url)
        let loaded = try store.house(for:package.record)
        XCTAssertEqual(loaded.allRooms.count,rooms.count)
        XCTAssertTrue(loaded.allRooms.contains {$0.name == "Bedroom" && abs(Polygon2D.area($0.floorPolygon)-14.84)<0.1})
        XCTAssertTrue(loaded.allRooms.contains {$0.name == "Living room / Kitchen" && abs(Polygon2D.area($0.floorPolygon)-22.12)<0.1})
        let reopened = RoomStore(location:location,allowsCloud:false);reopened.reload()
        XCTAssertEqual(try reopened.house(for:package.record),loaded)
        XCTAssertEqual(try Data(contentsOf:url.appendingPathComponent("structure.json")),try RoomPackage.encoder.encode(original))
        XCTAssertEqual(try Data(contentsOf:source),bytes)
    }
    func testRecoveryRejectsDoorBeyondObservedHost() throws {
        let (original,snapshots) = fixture()
        for variant in 0..<3 {
            let invalid = snapshots.map { scan -> ScanInput in
                var scan = scan
                for i in scan.surfaces.indices where scan.surfaces[i].category == .door {
                    if variant == 0 { scan.surfaces[i].dimensions.x = 4 }
                    if variant == 1 { scan.surfaces[i].transform.columns.3.y += 2 }
                    if variant == 2 { scan.surfaces[i].transform = .roomPlacement(x:2,y:1,z:-1.5,yaw:0) }
                }
                return scan
            }
            XCTAssertTrue(CaptureObservationRecovery.recover(original,snapshots:invalid).1.surfaces.isEmpty)
        }
        var report = CaptureObservationRecovery.recover(original,snapshots:snapshots).1
        let index = try XCTUnwrap(report.surfaces.firstIndex {$0.surface.category == .door})
        let evidence = report.surfaces[index]
        var door = evidence.surface;door.dimensions.x = 4
        report.surfaces[index] = .init(roomID:evidence.roomID,surface:door,snapshots:evidence.snapshots,highConfidenceSnapshots:evidence.highConfidenceSnapshots)
        XCTAssertThrowsError(try CaptureObservationRecovery.applying(report,to:original))
    }
    @MainActor func testCompletedSessionRecoveryOnOpenPreservesDisabledChoice() async throws {
        let (original,snapshots) = fixture()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let packageURL = root.appendingPathComponent("house.housescan")
        let package = try HousePackage.assemble(structure:original,name:"House",capturedStructureData:nil,usdzData:nil)
        try package.write(to:packageURL)
        let source = packageURL.appendingPathComponent("structure.json"),bytes = try Data(contentsOf:source)
        let sessions = ScanSessionStore(root:root.appendingPathComponent("sessions"))
        let session = try await sessions.create(kind:.house,projectID:nil,id:package.record.id)
        for snapshot in snapshots {
            let value = PersistedRoom(scan:snapshot,raw:Data(),partial:true)
            try await sessions.writeLatest(session.id,key:"room-"+snapshot.id.uuidString,data:JSONEncoder().encode(value))
        }
        // An active session must never supply final-library recovery.
        try await HouseCaptureObservationStore.recoverAvailable(id:session.id,in:packageURL,sessions:sessions)
        XCTAssertNil(try HouseCaptureObservationStore.read(in:packageURL))
        try await sessions.setState(session.id,.finalizing)
        try await sessions.setState(session.id,.completed)
        try await HouseCaptureObservationStore.recoverAvailable(id:session.id,in:packageURL,sessions:sessions)
        XCTAssertEqual(try HouseCaptureObservationStore.read(in:packageURL)?.surfaces.count,2)
        try HouseCaptureObservationStore.setApplied(false,in:packageURL)
        let disabled = try Data(contentsOf:packageURL.appendingPathComponent(HouseCaptureObservationStore.filename))
        try await HouseCaptureObservationStore.recoverAvailable(id:session.id,in:packageURL,sessions:sessions)
        XCTAssertEqual(try Data(contentsOf:packageURL.appendingPathComponent(HouseCaptureObservationStore.filename)),disabled)
        XCTAssertEqual(try Data(contentsOf:source),bytes)
    }
    private func fixture() -> (StructureInput,[ScanInput]) {
        var scan = SyntheticRooms.rectangularRoom(origin:.zero,width:4,depth:3)
        if let floor = scan.surfaces.firstIndex(where:{ $0.category == .floor }) {
            scan.surfaces[floor].polygonCorners = [SIMD3(-2,0,1.5),SIMD3(2,0,1.5),SIMD3(2,0,-1.5),SIMD3(-2,0,-1.5)]
        }
        scan.sectionLabels = [.kitchen,.bedroom]
        scan.sections = [.init(label:.kitchen,center:SIMD3(1,0,-1.5)),.init(label:.bedroom,center:SIMD3(3,0,-1.5))]
        let wall = ScanSurface(category:.wall,dimensions:SIMD3(3,2.5,0),transform:.roomPlacement(x:2,y:1.25,z:-1.5,yaw:.pi/2))
        let door = ScanSurface(category:.door,dimensions:SIMD3(0.9,2,0),transform:.roomPlacement(x:2,y:1,z:-1.5,yaw:.pi/2),parentID:wall.id)
        let snapshots = (0..<3).map { _ -> ScanInput in var value = scan;value.id = UUID();value.surfaces += [wall,door];return value }
        return (.init(rooms:[scan]),snapshots)
    }
    func testRepeatedHostedPartitionSeparatesRoomsAndPreservesOriginal() throws {
        let (original,snapshots) = fixture()
        let (planning,report) = CaptureObservationRecovery.recover(original,snapshots:snapshots)
        XCTAssertEqual(report.surfaces.count,2)
        XCTAssertEqual(try CaptureObservationRecovery.applying(report,to:original),planning)
        XCTAssertEqual(planning.rooms[0].surfaces.count,original.rooms[0].surfaces.count+2)
        XCTAssertEqual(try HouseBuilder().build(from:planning,name:"House").allRooms.count,2)
        var disabled = report;disabled.applied = false
        XCTAssertEqual(try CaptureObservationRecovery.applying(disabled,to:original),original)
        XCTAssertEqual(CaptureObservationRecovery.recover(original,snapshots:snapshots.reversed()).1,report)
        var short = report
        let index = try XCTUnwrap(short.surfaces.firstIndex {$0.surface.category == .wall})
        let evidence = short.surfaces[index]
        var surface = evidence.surface;surface.dimensions.x = 0.5
        short.surfaces[index] = .init(roomID:evidence.roomID,surface:surface,snapshots:evidence.snapshots,highConfidenceSnapshots:evidence.highConfidenceSnapshots)
        XCTAssertThrowsError(try CaptureObservationRecovery.applying(short,to:original))
    }
    func testRejectsSingleSnapshotDuplicatesDriftAndUnsupportedWalls() {
        let (original,snapshots) = fixture()
        XCTAssertTrue(CaptureObservationRecovery.recover(original,snapshots:Array(snapshots.prefix(2))).1.surfaces.isEmpty)
        XCTAssertTrue(CaptureObservationRecovery.recover(original,snapshots:Array(repeating:snapshots[0],count:5)).1.surfaces.isEmpty)
        let drifted = snapshots.map { s -> ScanInput in var s = s;for i in s.surfaces.indices { s.surfaces[i].transform.columns.3.x += 3 };return s }
        XCTAssertTrue(CaptureObservationRecovery.recover(original,snapshots:drifted).1.surfaces.isEmpty)
        let noDoors = snapshots.map { s -> ScanInput in var s = s;s.surfaces.removeAll { $0.category == .door };return s }
        XCTAssertTrue(CaptureObservationRecovery.recover(original,snapshots:noDoors).1.surfaces.isEmpty)
        var multi = original;multi.rooms.append(original.rooms[0])
        XCTAssertTrue(CaptureObservationRecovery.recover(multi,snapshots:snapshots).1.surfaces.isEmpty)
    }
    func testShortenedExistingWallRestoresObservedExtentWithoutDuplicateIDs() throws {
        var (original,snapshots) = fixture()
        let full = try XCTUnwrap(snapshots[0].walls.last)
        var short = full;short.dimensions.x = 1.5
        original.rooms[0].surfaces.append(short)
        // Five medium observations supported by repeatedly high-rated doors.
        snapshots += snapshots.prefix(2).map { snapshot in var value = snapshot;value.id = UUID();return value }
        for i in snapshots.indices {
            for j in snapshots[i].surfaces.indices where snapshots[i].surfaces[j].id == full.id { snapshots[i].surfaces[j].confidence = .medium }
        }
        let (planning,report) = CaptureObservationRecovery.recover(original,snapshots:snapshots)
        XCTAssertEqual(planning.rooms[0].walls.filter { $0.id == full.id }.count,1)
        XCTAssertEqual(planning.rooms[0].walls.first { $0.id == full.id }?.dimensions.x,full.dimensions.x)
        XCTAssertEqual(try HouseBuilder().build(from:planning,name:"House").allRooms.count,2)
        XCTAssertEqual(try CaptureObservationRecovery.applying(report,to:original),planning)
        XCTAssertEqual(original.rooms[0].walls.last?.dimensions.x,1.5)
    }
    func testFurnitureNameFallbackDoesNotCreateBoundaries() throws {
        var (original,_) = fixture()
        original.rooms[0].sections = []
        let bed = PlacedObject(id:UUID(),category:"bed",center:.init(x:1,y:1),size:.init(width:1,depth:2),height:1,angle:0,confidence:.high)
        XCTAssertEqual(RoomNaming.suggestedLabels(objects:[bed]),[.bedroom])
        XCTAssertEqual(try HouseBuilder().build(from:original,name:"House").allRooms.count,1)
    }
    func testSidecarIsReversibleAndRawStructureBytesStayUnchanged() throws {
        let (original,snapshots) = fixture(),report = CaptureObservationRecovery.recover(original,snapshots:snapshots).1
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("housescan")
        defer { try? FileManager.default.removeItem(at:root) }
        let raw = Data("original Apple capture".utf8)
        let package = try HousePackage.assemble(structure:original,name:"House",capturedStructureData:raw,usdzData:nil,observationRecovery:report)
        try package.write(to:root)
        let source = root.appendingPathComponent("structure.json"),before = try Data(contentsOf:source)
        XCTAssertEqual(try Data(contentsOf:root.appendingPathComponent("structure-apple.json")),raw)
        XCTAssertEqual(try HousePackage.readStructure(from:root),original)
        XCTAssertEqual(try HouseCaptureObservationStore.read(in:root),report)
        try HouseCaptureObservationStore.setApplied(false,in:root)
        XCTAssertEqual(try Data(contentsOf:source),before)
        XCTAssertEqual(try CaptureObservationRecovery.applying(HouseCaptureObservationStore.read(in:root),to:original),original)
    }
}
