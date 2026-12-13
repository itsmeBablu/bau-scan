import XCTest
@testable import RoomScanner

final class TapMeasurementAlignmentTests:XCTestCase {
    private func snapshot() -> ElementReview.Snapshot {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.transform = .identity;room.floorOutlineSource = .wallBoundary;room.openings = [];room.objects = []
        let p:[Point2D] = [.zero,.init(x:4,y:0),.init(x:4,y:4),.init(x:0,y:4)]
        room.floorPolygon = p
        room.walls = p.indices.map { .init(id:UUID(),segment:.init(start:p[$0],end:p[($0+1)%p.count]),height:2.5,thickness:0.1,confidence:.high) }
        return .init(id:UUID(),floorID:UUID(),room:room)
    }
    private func hit(_ p:TechnicalPoint3,_ time:Double) -> ElementMeasurement.Hit {
        .init(position:.init(x:p.x+10,y:p.y+2,z:p.z+5),normal:nil,method:.plane,frameID:UUID(),frameTime:time,ageSeconds:0.01,trackingStable:true)
    }
    func testReviewedFitBindsOnlyExactSnapshotTargetAndRetainsRawDistance() throws {
        let snapshot = snapshot(),anchors = TapMeasurementAlignment.anchors(snapshot.room),original = snapshot
        var draft = TapMeasurementDraft()
        let preview = try TapMeasurementAlignment.preview(session:draft.session,snapshot:snapshot,anchorIDs:[0,1,2],hits:(0..<3).map { hit(anchors[$0].position,Double($0+10)) })
        XCTAssertLessThan(try XCTUnwrap(preview.session.maximumResidual),1e-8)
        try draft.bind(preview,elementID:snapshot.room.walls[0].id,quantity:.wallLength,sources:[])
        try draft.add(hit(anchors[0].position,20));try draft.add(hit(anchors[1].position,21))
        let observation = try draft.observation(quantity:.wallLength)
        XCTAssertEqual(observation.metres,4,accuracy:1e-8);XCTAssertEqual(observation.snapshotID,snapshot.id)
        XCTAssertEqual(observation.roomID,snapshot.room.id);XCTAssertNil(observation.accuracyMm)
        XCTAssertEqual(observation.repeats[0].hits[0].position.x,10)
        var document = ElementMeasurement.Document(projectID:UUID());document.snapshots = [snapshot]
        document.sessions = [draft.session];document.observations = [observation];try document.validate()
        draft.invalidate();XCTAssertThrowsError(try draft.add(hit(anchors[2].position,22)))
        let retained = try draft.observation(quantity:.wallLength)
        XCTAssertEqual(retained.repeats,observation.repeats);XCTAssertEqual(retained.snapshotID,observation.snapshotID)
        draft.clearAssociation()
        let unbound = try draft.observation(quantity:.wallLength)
        XCTAssertNil(unbound.roomID);XCTAssertEqual(unbound.repeats,observation.repeats)
        document.sessions = [draft.session];document.observations = [unbound];try document.validate()
        XCTAssertEqual(snapshot,original)
    }
    func testAmbiguousEstimatedStaleInvertedAndWrongEpochMatchesAreRejected() throws {
        let snapshot = snapshot(),anchors = TapMeasurementAlignment.anchors(snapshot.room)
        let session = ElementMeasurement.Session(alignment:.unbound)
        let hits = (0..<3).map { hit(anchors[$0].position,Double($0+10)) }
        XCTAssertThrowsError(try TapMeasurementAlignment.preview(session:session,snapshot:snapshot,anchorIDs:[0,0,2],hits:hits))
        XCTAssertThrowsError(try TapMeasurementAlignment.preview(session:session,snapshot:snapshot,anchorIDs:[0,3,2],hits:hits))
        var stale = hits;stale[0].ageSeconds = 0.6
        XCTAssertThrowsError(try TapMeasurementAlignment.preview(session:session,snapshot:snapshot,anchorIDs:[0,1,2],hits:stale))
        var estimated = snapshot;estimated.room.floorOutlineSource = .boundsEstimate
        estimated.room.floorPolygon = [.init(x:-1,y:-1),.init(x:5,y:-1),.init(x:5,y:5),.init(x:-1,y:5)]
        XCTAssertTrue(TapMeasurementAlignment.anchors(estimated.room).isEmpty)
        let preview = try TapMeasurementAlignment.preview(session:session,snapshot:snapshot,anchorIDs:[0,1,2],hits:hits)
        var differentEpoch = TapMeasurementDraft()
        XCTAssertThrowsError(try differentEpoch.bind(preview,elementID:snapshot.room.walls[0].id,quantity:.wallLength,sources:[]))
    }
}

extension TapMeasurementAlignmentTests {
    func testBoundEvidenceReopensAgainstExactSnapshotAndBecomesHistoricalAfterGeometryChanges() throws {
        let snapshot = snapshot(),anchors = TapMeasurementAlignment.anchors(snapshot.room)
        var draft = TapMeasurementDraft()
        let preview = try TapMeasurementAlignment.preview(session:draft.session,snapshot:snapshot,anchorIDs:[0,1,2],hits:(0..<3).map { hit(anchors[$0].position,Double($0+10)) })
        try draft.bind(preview,elementID:snapshot.room.walls[0].id,quantity:.wallLength,sources:[])
        try draft.add(hit(anchors[0].position,20));try draft.add(hit(anchors[1].position,21))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),projectID = UUID()
        defer { try? FileManager.default.removeItem(at:root) }
        var floor = ProjectLayoutRevision.Floor(id:snapshot.floorID,name:"Floor",order:0,elevation:0,house:House(room:snapshot.room),sources:[])
        let original = floor,observation = try draft.observation(quantity:.wallLength)
        let stored = try ElementMeasurementStore.append(root:root,projectID:projectID,expectedRevision:0,floor:floor,snapshots:[snapshot],sessions:[draft.session],observations:[observation])
        XCTAssertEqual(try ElementMeasurementStore.read(root:root,projectID:projectID),stored)
        XCTAssertEqual(ElementMeasurement.mapping(observation,in:stored,to:floor),.exactSavedID)
        XCTAssertEqual(floor,original)
        floor.house.stories[0].rooms[0].walls[0].segment.end.x += 0.1
        XCTAssertEqual(ElementMeasurement.mapping(observation,in:stored,to:floor),.historical)
        XCTAssertEqual(try ElementMeasurementStore.read(root:root,projectID:projectID),stored)
        XCTAssertThrowsError(try ElementMeasurementStore.append(root:root,projectID:projectID,expectedRevision:1,floor:floor,snapshots:[snapshot],sessions:[draft.session],observations:[try draft.observation(quantity:.wallLength)]))
    }
}

extension TapMeasurementAlignmentTests {
    func testAlignedTapCorrectionIsExplicitAndRetainsTapProvenance() throws {
        let snapshot = snapshot(),anchors = TapMeasurementAlignment.anchors(snapshot.room)
        var draft = TapMeasurementDraft()
        let preview = try TapMeasurementAlignment.preview(session:draft.session,snapshot:snapshot,anchorIDs:[0,1,2],hits:(0..<3).map { hit(anchors[$0].position,Double($0+10)) })
        try draft.bind(preview,elementID:snapshot.room.walls[0].id,quantity:.wallLength,sources:[])
        try draft.add(hit(anchors[0].position,20))
        var end = anchors[1].position;end.x += 0.1
        try draft.add(hit(end,21))
        let observation = try draft.observation(quantity:.wallLength)
        var document = ElementMeasurement.Document(projectID:UUID());document.snapshots = [snapshot];document.sessions = [draft.session];document.observations = [observation]
        let floor = ProjectLayoutRevision.Floor(id:snapshot.floorID,name:"Floor",order:0,elevation:0,house:House(room:snapshot.room),sources:[])
        XCTAssertTrue(ElementDimensionOverride.canApply(observation,in:document,to:floor))
        let proposal = try ElementDimensionOverride.propose(observation,document:document,floor:floor)
        XCTAssertEqual(floor.house.allRooms[0].walls[0].length,4,accuracy:1e-8)
        XCTAssertEqual(proposal.adjusted.house.allRooms[0].walls[0].length,4.1,accuracy:1e-8)
        let record = try XCTUnwrap(proposal.adjusted.elementDimensionOverrides?.first)
        XCTAssertEqual(record.source,.tap);XCTAssertNil(record.accuracyMm);XCTAssertEqual(record.sourceMethod,ElementMeasurement.Source.tap.method)
        try ElementDimensionOverride.validateEvidence(.init(projectID:document.projectID,revision:1,floors:[proposal.adjusted],unresolved:[]),document:document)
        draft.clearAssociation()
        let unbound = try draft.observation(quantity:.wallLength)
        document.sessions = [draft.session];document.observations = [unbound]
        XCTAssertFalse(ElementDimensionOverride.canApply(unbound,in:document,to:floor))
        XCTAssertThrowsError(try ElementDimensionOverride.propose(unbound,document:document,floor:floor))
    }
}

extension TapMeasurementAlignmentTests {
    func testFrameCornersSupportLegacyRoomWithoutInventingFloorCorners() throws {
        var snapshot = snapshot();snapshot.room.floorOutlineSource = nil
        let wall = snapshot.room.walls[0];snapshot.room.walls = [wall]
        snapshot.room.openings = [.init(id:UUID(),kind:.door,wallID:wall.id,center:.init(x:2,y:0),width:1,height:2,sillHeight:0,angle:0,confidence:.high)]
        let anchors = TapMeasurementAlignment.anchors(snapshot.room)
        XCTAssertEqual(anchors.count,4)
        XCTAssertFalse(anchors.contains {$0.labelKey == "Saved floor corner"})
        XCTAssertEqual(anchors.filter {$0.position.y == 2}.count,2)
        let draft = TapMeasurementDraft()
        let preview = try TapMeasurementAlignment.preview(session:draft.session,snapshot:snapshot,anchorIDs:[0,1,2],hits:(0..<3).map { hit(anchors[$0].position,Double($0+10)) })
        XCTAssertEqual(preview.session.alignment,.confirmedRigid)
        XCTAssertLessThan(try XCTUnwrap(preview.session.maximumResidual),1e-8)
        snapshot.room.openings[0].wallID = UUID()
        XCTAssertTrue(TapMeasurementAlignment.anchors(snapshot.room).isEmpty)
    }
}
