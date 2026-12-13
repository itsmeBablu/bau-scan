import XCTest
@testable import RoomScanner

final class ElementDimensionOverrideTests:XCTestCase {
    private func fixture(_ quantity:ElementMeasurement.Quantity,_ metres:Double) throws -> (ProjectLayoutRevision.Floor,ElementMeasurement.Document,ElementMeasurement.Observation) {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[])
        if quantity == .clearCeilingHeight {
            let bottom = room.floorPolygon.map(room.transform.apply).map { TechnicalPoint3(x:$0.x,y:0,z:-$0.y) }
            let top = bottom.map { TechnicalPoint3(x:$0.x,y:2.5,z:$0.z) }
            var faces:[ArchitecturalEnvelope.Face] = [.init(id:UUID(),kind:.floor,vertices:bottom,inferred:false),.init(id:UUID(),kind:.ceiling,vertices:Array(top.reversed()),inferred:false)]
            for i in bottom.indices { let j = (i+1)%bottom.count;faces.append(.init(id:UUID(),kind:.wall,vertices:[bottom[i],top[i],top[j],bottom[j]],inferred:false)) }
            floor.envelope = .init(faces:faces)
            let source = ProjectReference(kind:.technicalRoom,itemID:UUID(),library:"local")
            floor.sources = [source]
            floor.envelopeRegistration = .init(source:source,matches:[bottom[0],bottom[1],top[0]].map {.init(survey:$0,architecture:$0)},maximumResidual:0)
        }
        let target:UUID? = quantity == .wallLength ? room.walls[0].id : quantity == .clearCeilingHeight ? nil : room.openings[0].id
        var document = ElementMeasurement.Document(projectID:UUID())
        let (snapshot,observation) = try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:target,quantity:quantity,source:.laser,values:[metres])
        document.snapshots = [snapshot];document.observations = [observation]
        return (floor,document,observation)
    }
    func testOpeningHeightCorrectionIsExplicitTypedAndRetainsEvidence() throws {
        let (floor,document,observation) = try fixture(.openingHeight,2.2)
        let encoder = JSONEncoder();encoder.outputFormatting = [.sortedKeys]
        let original = floor,bytes = try encoder.encode(document)
        let proposal = try ElementDimensionOverride.propose(observation,document:document,floor:floor)
        XCTAssertEqual(proposal.original,original)
        let opening = try XCTUnwrap(proposal.adjusted.house.allRooms[0].openings.first(where:{$0.id == observation.elementID}))
        XCTAssertEqual(opening.height,2.2)
        XCTAssertEqual(opening.width,floor.house.allRooms[0].openings[0].width)
        XCTAssertEqual(opening.kind,floor.house.allRooms[0].openings[0].kind)
        XCTAssertEqual(proposal.adjusted.house.allRooms[0].walls,floor.house.allRooms[0].walls)
        XCTAssertEqual(try encoder.encode(document),bytes)
        let record = try XCTUnwrap(proposal.adjusted.elementDimensionOverrides?.first)
        XCTAssertTrue(record.matches(document));XCTAssertTrue(record.matchesCurrentGeometry(proposal.adjusted));XCTAssertNil(record.accuracyMm)
        var tampered = proposal.adjusted;tampered.house.stories[0].rooms[0].openings[0].height = 2.3
        XCTAssertThrowsError(try record.validate(in:tampered))
    }
    func testUnsafeHostAndStaleOrUnsupportedEvidenceAreRejected() throws {
        let (floor,document,observation) = try fixture(.openingWidth,100)
        XCTAssertThrowsError(try ElementDimensionOverride.propose(observation,document:document,floor:floor))
        var changed = floor;changed.house.stories[0].rooms[0].name = "Changed"
        XCTAssertThrowsError(try ElementDimensionOverride.propose(observation,document:document,floor:changed))
        let (ceiling,ceilingDoc,height) = try fixture(.clearCeilingHeight,1)
        XCTAssertThrowsError(try ElementDimensionOverride.propose(height,document:ceilingDoc,floor:ceiling))
    }
    func testHorizontalClearHeightAndWallLengthReuseDerivedGeometryAndLocks() throws {
        let (floor,document,height) = try fixture(.clearCeilingHeight,2.8)
        let raised = try ElementDimensionOverride.propose(height,document:document,floor:floor).adjusted
        XCTAssertEqual(raised.house.allRooms[0].ceilingHeight,2.8...2.8)
        XCTAssertTrue(raised.house.allRooms[0].walls.allSatisfy {$0.height == 2.8})
        XCTAssertEqual(raised.house.allRooms[0].floorPolygon,floor.house.allRooms[0].floorPolygon)
        XCTAssertEqual(try XCTUnwrap(raised.envelope?.analyze().volume),Polygon2D.area(floor.house.allRooms[0].floorPolygon)*2.8,accuracy:1e-8)
        XCTAssertEqual(raised.elementDimensionOverrides?.first?.originalEnvelope,floor.envelope)
        var unsupported = floor;unsupported.envelope = nil;unsupported.envelopeRegistration = nil
        XCTAssertThrowsError(try ElementDimensionOverride.propose(height,document:document,floor:unsupported))
        let (wallFloor,wallDoc,length) = try fixture(.wallLength,4.2)
        let corrected = try ElementDimensionOverride.propose(length,document:wallDoc,floor:wallFloor).adjusted
        XCTAssertEqual(corrected.fieldWallLengths?.first?.metres,4.2)
        XCTAssertTrue(LayoutMeasurementResolution.lockedWalls(corrected).contains(length.elementID!))
        var stale = wallFloor;stale.fieldWallLengths = [.init(wallID:length.elementID!,metres:4)]
        XCTAssertThrowsError(try ElementDimensionOverride.propose(length,document:wallDoc,floor:stale))
    }
}

extension ElementDimensionOverrideTests {
    func testAcceptedRevisionRequiresEvidenceAndUndoRetainsSourceHistory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let (floor,document,observation) = try fixture(.openingHeight,2.2)
        let original = ProjectLayoutRevision(projectID:document.projectID,revision:1,floors:[floor],unresolved:[])
        try ProjectLayoutStore.apply(original,expectedRevision:nil,root:root)
        let corrected = try ElementDimensionOverride.propose(observation,document:document,floor:floor).adjusted
        let next = ProjectLayoutRevision(projectID:document.projectID,revision:2,floors:[corrected],unresolved:[])
        let file = ProjectLayoutStore.url(root:root,projectID:document.projectID),before = try Data(contentsOf:file)
        XCTAssertThrowsError(try ProjectLayoutStore.apply(next,expectedRevision:1,root:root))
        XCTAssertEqual(try Data(contentsOf:file),before)
        try ElementMeasurementStore.append(root:root,projectID:document.projectID,expectedRevision:0,floor:floor,snapshots:document.snapshots,observations:document.observations)
        let evidenceFile = ElementMeasurementStore.url(root:root,projectID:document.projectID),evidenceBytes = try Data(contentsOf:evidenceFile)
        let accepted = try ProjectLayoutStore.apply(next,expectedRevision:1,root:root)
        XCTAssertEqual(accepted.current.floors[0],corrected)
        let undone = try ProjectLayoutStore.undo(root:root,projectID:document.projectID,expectedRevision:2)
        XCTAssertEqual(undone.current.floors[0],floor)
        XCTAssertEqual(try Data(contentsOf:evidenceFile),evidenceBytes)
    }
    func testDrawingZipRequiresAndIncludesMatchingMeasurementCompanion() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let (floor,document,observation) = try fixture(.openingHeight,2.2)
        let corrected = try ElementDimensionOverride.propose(observation,document:document,floor:floor).adjusted
        let revision = ProjectLayoutRevision(projectID:document.projectID,revision:2,floors:[corrected],unresolved:[])
        let zip = root.appendingPathComponent("House.zip")
        XCTAssertThrowsError(try ProjectLayoutExporter.writeCustom(revision,projectName:"House",locale:Locale(identifier:"en_US"),unit:.meters,items:[.json],to:zip))
        XCTAssertFalse(FileManager.default.fileExists(atPath:zip.path))
        try ProjectLayoutExporter.writeCustom(revision,projectName:"House",locale:Locale(identifier:"en_US"),unit:.meters,items:[.json],measurementEvidence:document,to:zip)
        #if os(macOS)
        let output = root.appendingPathComponent("unpacked")
        let process = Process();process.executableURL = URL(fileURLWithPath:"/usr/bin/unzip");process.arguments = ["-q",zip.path,"-d",output.path]
        try process.run();process.waitUntilExit();XCTAssertEqual(process.terminationStatus,0)
        let bundle = output.appendingPathComponent("House")
        let decoded = try JSONDecoder().decode(ElementMeasurement.Document.self,from:Data(contentsOf:bundle.appendingPathComponent("Evidence/element-measurements.json")))
        XCTAssertEqual(decoded,document)
        let manifest = try JSONDecoder().decode(ProjectLayoutExporter.Manifest.self,from:Data(contentsOf:bundle.appendingPathComponent("manifest.json")))
        XCTAssertTrue(manifest.files.contains("Evidence/element-measurements.json"))
        #endif
    }
    func testSharedOpeningChangesBothFinishedFaceObservationsWithoutMovingWalls() throws {
        func room(_ x:Double,_ right:Bool) -> FloorPlan {
            var value = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:right ? "Right" : "Left")
            value.id = UUID();value.transform = .identity;value.objects = []
            let p:[Point2D] = [.init(x:x,y:0),.init(x:x+2,y:0),.init(x:x+2,y:2),.init(x:x,y:2)]
            value.floorPolygon = p;value.floorOutlineSource = .wallBoundary
            value.walls = p.indices.map {.init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%4]),height:2.5,thickness:0.1,confidence:.high)}
            value.openings = [.init(id:UUID(),kind:.window,wallID:value.walls[right ? 3 : 1].id,center:.init(x:right ? x : x+2,y:1),width:0.8,height:1,sillHeight:0.9,angle:.pi/2,confidence:.high)]
            return value
        }
        let left = room(0,false),right = room(2.12,true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(name:"House",stories:[.init(index:0,rooms:[left,right])]),sources:[])
        var document = ElementMeasurement.Document(projectID:UUID())
        let (snapshot,observation) = try ElementMeasurementEntry.make(document:document,floor:floor,roomID:left.id,elementID:left.openings[0].id,quantity:.openingWidth,source:.laser,values:[0.9])
        document.snapshots = [snapshot];document.observations = [observation]
        let proposed = try ElementDimensionOverride.propose(observation,document:document,floor:floor)
        XCTAssertEqual(proposed.affected.count,2)
        XCTAssertTrue(proposed.adjusted.house.allRooms.allSatisfy {$0.openings[0].width == 0.9})
        XCTAssertEqual(proposed.adjusted.house.allRooms.map(\.walls),floor.house.allRooms.map(\.walls))
        XCTAssertEqual(proposed.adjusted.house.allRooms.map {$0.openings[0].center},floor.house.allRooms.map {$0.openings[0].center})
    }
}

extension ElementDimensionOverrideTests {
    func testAddingAlignedCaptureRetainsLocksThroughAcceptReopenAndUndo() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Measured bedroom")
        let base = ProjectReference(kind:.room,itemID:room.id,library:"local")
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[base])
        floor.fieldWallLengths = [.init(wallID:room.walls[0].id,metres:room.walls[0].length)]
        var document = ElementMeasurement.Document(projectID:UUID())
        let (snapshot,observation) = try ElementMeasurementEntry.make(document:document,floor:floor,roomID:room.id,elementID:room.openings[0].id,quantity:.openingHeight,source:.laser,values:[2.2])
        document.snapshots = [snapshot];document.observations = [observation]
        let corrected = try ElementDimensionOverride.propose(observation,document:document,floor:floor).adjusted
        let before = corrected
        let incoming = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Living room")
        let candidate = House(room:incoming),reference = ProjectReference(kind:.room,itemID:incoming.id,library:"local")
        let placement = Transform2D(translation:.init(x:10,y:2),rotation:0.3)
        let matches = incoming.floorPolygon.prefix(3).map(incoming.transform.apply).map { RoomFeatureAlignment.Match(local:$0,floor:placement.apply($0)) }
        let result = try ProjectFloorAssembly.addingAlignedCapture(candidate,reference:reference,matches:matches,to:corrected)
        XCTAssertEqual(corrected,before)
        XCTAssertEqual(result.id,corrected.id);XCTAssertEqual(result.name,corrected.name);XCTAssertEqual(result.order,corrected.order);XCTAssertEqual(result.elevation,corrected.elevation)
        XCTAssertEqual(result.elementDimensionOverrides,corrected.elementDimensionOverrides)
        XCTAssertEqual(result.fieldWallLengths,corrected.fieldWallLengths)
        XCTAssertEqual(result.house.allRooms.first(where:{$0.id == room.id}),corrected.house.allRooms[0])
        let added = try XCTUnwrap(result.house.allRooms.first(where:{$0.id == incoming.id}))
        XCTAssertEqual(added.walls,incoming.walls);XCTAssertEqual(added.openings,incoming.openings);XCTAssertEqual(added.floorPolygon,incoming.floorPolygon)
        XCTAssertLessThan(added.transform.translation.distance(to:placement.apply(incoming.transform.translation)),1e-8)
        XCTAssertEqual(added.transform.rotation,incoming.transform.rotation+placement.rotation,accuracy:1e-8)
        XCTAssertEqual(Set(result.sources),Set([base,reference]))
        XCTAssertEqual(result.roomRegistrations?.first?.source,reference)
        let lock = try XCTUnwrap(result.elementDimensionOverrides?.first)
        XCTAssertTrue(lock.locked);XCTAssertTrue(lock.matches(document));XCTAssertTrue(lock.matchesCurrentGeometry(result))
        try lock.validate(in:result)
        var tampered = result;tampered.house.stories[0].rooms[0].openings[0].height = 2.3
        XCTAssertThrowsError(try lock.validate(in:tampered))
        XCTAssertThrowsError(try ProjectFloorAssembly.addingAlignedCapture(candidate,reference:reference,matches:matches,to:result))

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        try ElementMeasurementStore.append(root:root,projectID:document.projectID,expectedRevision:0,floor:floor,snapshots:document.snapshots,observations:document.observations)
        let evidenceFile = ElementMeasurementStore.url(root:root,projectID:document.projectID)
        let evidenceBytes = try Data(contentsOf:evidenceFile)
        let initial = ProjectLayoutRevision(projectID:document.projectID,revision:1,floors:[corrected],unresolved:[])
        try ProjectLayoutStore.apply(initial,expectedRevision:nil,root:root)
        let next = ProjectLayoutRevision(projectID:document.projectID,revision:2,floors:[result],unresolved:[])
        try ProjectLayoutStore.apply(next,expectedRevision:1,root:root)
        XCTAssertEqual(try ProjectLayoutStore.read(root:root,projectID:document.projectID)?.current,next)
        let undone = try ProjectLayoutStore.undo(root:root,projectID:document.projectID,expectedRevision:2)
        XCTAssertEqual(undone.current.floors,[corrected])
        XCTAssertEqual(try Data(contentsOf:evidenceFile),evidenceBytes)
    }
}
