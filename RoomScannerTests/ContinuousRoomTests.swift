import XCTest
import simd
@testable import RoomScanner

final class ContinuousRoomTests:XCTestCase {
    func testBentDividerJunctionGraphFindsThreeSupportedCells() throws {
        let capture = scan(partitionLength:1)
        var plan = FloorPlanBuilder().build(from:capture,name:"Branched corridor")
        plan.transform = .identity;plan.floorOutlineSource = .wallBoundary
        plan.floorPolygon = [.zero,.init(x:6,y:0),.init(x:6,y:6),.init(x:0,y:6)]
        plan.openings = [];plan.objects = []
        let edges:[Segment2D] = [.init(start:.init(x:0,y:2),end:.init(x:3,y:2)),
            .init(start:.init(x:3,y:2),end:.init(x:3,y:4)),
            .init(start:.init(x:3,y:4),end:.init(x:6,y:4)),
            .init(start:.init(x:3,y:3),end:.init(x:5,y:3)),
            .init(start:.init(x:5,y:3),end:.init(x:5,y:0))]
        plan.walls = edges.map {Wall(id:UUID(),segment:$0,height:2.5,thickness:0.1,confidence:.high)}
        let original = plan
        let rooms = RoomRegionBuilder.rooms(from:plan,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(rooms.count,3)
        XCTAssertEqual(rooms.reduce(0){$0+Polygon2D.area($1.floorPolygon)},36,accuracy:1e-8)
        XCTAssertTrue(rooms.allSatisfy {Polygon2D.triangulation($0.floorPolygon).complete})
        XCTAssertTrue(rooms.flatMap(\.walls).allSatisfy {original.walls.contains($0)})
        XCTAssertEqual(plan,original)
        var extended = plan
        extended.walls[0].segment.start.x = -1
        extended.walls[2].segment.end.x = 7
        extended.walls[4].segment.end.y = -1
        let clipped = RoomRegionBuilder.rooms(from:extended,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(clipped.count,3)
        XCTAssertEqual(clipped.reduce(0){$0+Polygon2D.area($1.floorPolygon)},36,accuracy:1e-8)
        XCTAssertTrue(clipped.flatMap(\.walls).allSatisfy {extended.walls.contains($0)})
        // A wall shared with an adjacent region can extend well beyond this
        // contour. Its midpoint is outside, but its interior interval still
        // completes the observed divider. Source segments must remain whole.
        var spanning = plan
        spanning.walls[0].segment.start.x = -10
        spanning.walls[2].segment.end.x = 16
        spanning.walls[4].segment.end.y = -10
        let spanningBefore = spanning
        let spanningRooms = RoomRegionBuilder.rooms(from:spanning,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(spanningRooms.count,3)
        XCTAssertEqual(spanningRooms.reduce(0){$0+Polygon2D.area($1.floorPolygon)},36,accuracy:1e-8)
        XCTAssertTrue(spanningRooms.flatMap(\.walls).allSatisfy {spanning.walls.contains($0)})
        XCTAssertEqual(spanning,spanningBefore)
        var reordered = plan;reordered.walls.reverse()
        let reversedRooms = RoomRegionBuilder.rooms(from:reordered,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(reversedRooms.map(\.floorPolygon),rooms.map(\.floorPolygon))
        XCTAssertEqual(reversedRooms.map(\.id),rooms.map(\.id))
        XCTAssertEqual(reversedRooms.map {Set($0.walls.map(\.id))},rooms.map {Set($0.walls.map(\.id))})
        // A missing branch junction cannot create a third cell; the original
        // complete bent divider still supports its two rooms.
        plan.walls[3].segment.start.x += 0.02
        XCTAssertEqual(RoomRegionBuilder.rooms(from:plan,scan:capture,useConnectedDividers:true).count,2)
    }
    func testCapturedDoorThresholdSupportsBentBoundaryWithoutCreatingWallSolid() throws {
        let capture = scan(partitionLength:1)
        var plan = FloorPlanBuilder().build(from:capture,name:"Doorway divider")
        plan.transform = .identity;plan.floorOutlineSource = .wallBoundary
        plan.floorPolygon = [.zero,.init(x:4,y:0),.init(x:4,y:4),.init(x:0,y:4)]
        let edges:[Segment2D] = [.init(start:.init(x:0,y:1),end:.init(x:0.7,y:1)),
            .init(start:.init(x:1.3,y:1),end:.init(x:2,y:1)),
            .init(start:.init(x:2,y:1),end:.init(x:2,y:3)),.init(start:.init(x:2,y:3),end:.init(x:4,y:3))]
        plan.walls = edges.map {Wall(id:UUID(),segment:$0,height:2.5,thickness:0.1,confidence:.high)}
        plan.objects = [];plan.openings = [.init(id:UUID(),kind:.door,wallID:plan.walls[0].id,
            center:.init(x:1,y:1),width:0.6,height:2,sillHeight:0,angle:0,confidence:.high)]
        let before = plan,rooms = RoomRegionBuilder.rooms(from:plan,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(rooms.count,2)
        XCTAssertEqual(rooms.reduce(0){$0+Polygon2D.area($1.floorPolygon)},16,accuracy:1e-8)
        XCTAssertEqual(plan,before)
        XCTAssertTrue(rooms.flatMap(\.walls).allSatisfy {before.walls.contains($0)})
        XCTAssertTrue(rooms.flatMap(\.openings).allSatisfy {before.openings.contains($0)})
        // A jamb can terminate at an observed wall interior, without extending
        // that wall or relocating its original endpoints.
        var junction = plan
        junction.walls[1].segment.start = .init(x:1.3,y:0)
        junction.walls[1].segment.end = .init(x:1.3,y:4)
        let junctionRooms = RoomRegionBuilder.rooms(from:junction,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(junctionRooms.count,3)
        XCTAssertEqual(junctionRooms.reduce(0){$0+Polygon2D.area($1.floorPolygon)},16,accuracy:1e-8)
        XCTAssertTrue(junctionRooms.flatMap(\.walls).allSatisfy {junction.walls.contains($0)})
        var unsupportedJunction = junction
        unsupportedJunction.walls[1].segment.start.x += 0.02
        unsupportedJunction.walls[1].segment.end.x += 0.02
        XCTAssertLessThan(RoomRegionBuilder.rooms(from:unsupportedJunction,scan:capture,useConnectedDividers:true).count,3)
        for invalid in 0..<4 {
            var changed = plan
            switch invalid {
            case 0:changed.openings[0].wallID = nil
            case 1:changed.openings[0].kind = .window
            case 2:changed.openings[0].sillHeight = 1
            default:changed.openings[0].width = 0.5
            }
            XCTAssertEqual(RoomRegionBuilder.rooms(from:changed,scan:capture,useConnectedDividers:true).count,1)
        }
    }
    func testConnectedBentDividerSeparatesWithoutExtendingObservedWalls() throws {
        let capture = scan(partitionLength:1)
        var plan = FloorPlanBuilder().build(from:capture,name:"Bent corridor")
        plan.transform = .identity;plan.floorOutlineSource = .wallBoundary
        plan.floorPolygon = [.zero,.init(x:4,y:0),.init(x:4,y:4),.init(x:0,y:4)]
        plan.openings = [];plan.objects = []
        let vertices:[Point2D] = [.init(x:0,y:1),.init(x:2,y:1),.init(x:2,y:3),.init(x:4,y:3)]
        plan.walls = zip(vertices,vertices.dropFirst()).map {Wall(id:UUID(),segment:.init(start:$0,end:$1),height:2.5,thickness:0.1,confidence:.high)}
        let before = plan,rooms = RoomRegionBuilder.rooms(from:plan,scan:capture,useConnectedDividers:true)
        XCTAssertEqual(rooms.count,2)
        XCTAssertEqual(rooms.reduce(0){$0+Polygon2D.area($1.floorPolygon)},16,accuracy:1e-8)
        XCTAssertEqual(plan,before)
        XCTAssertEqual(Set(rooms.flatMap(\.walls).map(\.id)),Set(plan.walls.map(\.id)))
        XCTAssertTrue(rooms.flatMap(\.walls).allSatisfy {plan.walls.contains($0)})
        var reversed = plan;reversed.walls.reverse()
        XCTAssertEqual(RoomRegionBuilder.rooms(from:reversed,scan:capture,useConnectedDividers:true).map(\.floorPolygon),rooms.map(\.floorPolygon))
        for branch in [Segment2D(start:.init(x:1,y:2),end:.init(x:3,y:2)),
                       .init(start:.init(x:2,y:2),end:.init(x:3,y:2))] {
            var ambiguous = plan
            ambiguous.walls.append(Wall(id:UUID(),segment:branch,height:2.5,thickness:0.1,confidence:.high))
            let retained = RoomRegionBuilder.rooms(from:ambiguous,scan:capture,useConnectedDividers:true)
            XCTAssertEqual(retained.count,2)
            XCTAssertEqual(retained.reduce(0){$0+Polygon2D.area($1.floorPolygon)},16,accuracy:1e-8)
            XCTAssertTrue(retained.flatMap(\.walls).contains(where:{$0.segment == branch}))
        }
        plan.walls[1].segment.start.y += 0.02
        XCTAssertEqual(RoomRegionBuilder.rooms(from:plan,scan:capture,useConnectedDividers:true).count,1)
    }
    func testSupportedSmallCompartmentIsNotDiscardedByOneSquareMetreCutoff() throws {
        let capture = scan(partitionLength:3)
        var plan = FloorPlanBuilder().build(from:capture,name:"Small room")
        plan.transform = .identity;plan.floorOutlineSource = .wallBoundary
        plan.floorPolygon = [.zero,.init(x:2,y:0),.init(x:2,y:2),.init(x:0,y:2)]
        let divider = Wall(id:UUID(),segment:.init(start:.init(x:0.4,y:0),end:.init(x:0.4,y:2)),height:2.5,thickness:0.1,confidence:.high)
        plan.walls = [divider];plan.openings = [];plan.objects = []
        let before = plan,rooms = RoomRegionBuilder.rooms(from:plan,scan:capture,minimumRegionArea:0.1)
        XCTAssertEqual(RoomRegionBuilder.rooms(from:plan,scan:capture).count,1)
        XCTAssertEqual(rooms.count,2)
        let areas = rooms.map {Polygon2D.area($0.floorPolygon)}.sorted()
        XCTAssertEqual(try XCTUnwrap(areas.first),0.8,accuracy:1e-8)
        XCTAssertEqual(areas.reduce(0,+),4,accuracy:1e-8)
        XCTAssertEqual(plan,before)
        XCTAssertTrue(rooms.allSatisfy {$0.walls == [divider]})
        XCTAssertEqual(rooms,RoomRegionBuilder.rooms(from:plan,scan:capture,minimumRegionArea:0.1))
        // A freestanding wall and labels still cannot invent this compartment.
        plan.walls[0].segment = .init(start:.init(x:0.4,y:0.5),end:.init(x:0.4,y:1.5))
        XCTAssertEqual(RoomRegionBuilder.rooms(from:plan,scan:capture,minimumRegionArea:0.1).count,1)
    }
    func testOutsidePinDisplayStaysInsideRoomWithoutChangingObservation() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let original = TechnicalPoint3(x:100,y:100,z:100)
        let shown = ScanNoteRegistration.contained(original,in:room)
        XCTAssertTrue(Polygon2D.contains(room.floorPolygon,.init(x:shown.x,y:-shown.z)))
        XCTAssertLessThan(shown.y,room.ceilingHeight.upperBound)
        XCTAssertEqual(original.x,100)
    }
    private func scan(partitionLength:Float) -> ScanInput {
        var scan = SyntheticRooms.rectangularRoom(origin:.zero,width:4,depth:3)
        if let floor = scan.surfaces.firstIndex(where:{ $0.category == .floor }) {
            scan.surfaces[floor].polygonCorners = [SIMD3(-2,0,1.5),SIMD3(2,0,1.5),SIMD3(2,0,-1.5),SIMD3(-2,0,-1.5)]
        }
        scan.surfaces.append(ScanSurface(category:.wall,dimensions:SIMD3(partitionLength,2.5,0),transform:.roomPlacement(x:2,y:1.25,z:-1.5,yaw:.pi/2)))
        scan.sections = [.init(label:.kitchen,center:SIMD3(1,0,-1.5)),.init(label:.bedroom,center:SIMD3(3,0,-1.5))]
        return scan
    }
    func testContinuousCaptureUsesObservedPartitionAndSpatialRoomNames() throws {
        let capture = scan(partitionLength:3)
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        XCTAssertEqual(house.allRooms.count,2)
        XCTAssertEqual(house.allRooms.map(\.label),[.kitchen,.bedroom])
        for room in house.allRooms { XCTAssertEqual(RoomMeasurements(plan:room).floorArea,6,accuracy:0.001) }
        XCTAssertEqual(Set(house.allRooms.map(\.id)).count,2)
        XCTAssertTrue(house.allRooms.allSatisfy { $0.sourceCaptureID == capture.id })
        let reopened = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        XCTAssertEqual(house.allRooms.map(\.id),reopened.allRooms.map(\.id))
        XCTAssertEqual(ProjectScanSummary(house:house).rooms,2)
    }
    func testPartitionedStudioFloorsStayInTheirRoomFrame() throws {
        let capture = scan(partitionLength:3)
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        let document = SceneEditDocument.seed(house:house,source:.house,id:house.id,scans:[capture])
        let regions = try XCTUnwrap(document.floorRegions)
        XCTAssertEqual(Set(regions.map(\.roomID)),Set(house.allRooms.map(\.id)))
        for region in regions {
            let room = try XCTUnwrap(house.allRooms.first { $0.id == region.roomID })
            let actual = Rect2D.bounding(region.polygon),expected = Rect2D.bounding(room.floorPolygon)
            XCTAssertEqual(actual.minX,expected.minX,accuracy:0.001)
            XCTAssertEqual(actual.maxX,expected.maxX,accuracy:0.001)
            XCTAssertEqual(actual.minY,expected.minY,accuracy:0.001)
            XCTAssertEqual(actual.maxY,expected.maxY,accuracy:0.001)
            XCTAssertEqual(Polygon2D.area(region.polygon),RoomMeasurements(plan:room).floorArea,accuracy:0.001)
        }
    }

    func testOpenPlanNamesRetainEverySpatialSectionAfterPartitioning() throws {
        var capture = scan(partitionLength:3)
        capture.sections?.append(.init(label:.livingRoom,center:SIMD3(3,0,-1)))
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        let openPlan = try XCTUnwrap(house.allRooms.first { $0.label == .bedroom })
        let expected = RoomNaming().proposedName(for:[.bedroom,.livingRoom],existingNames:[])
        XCTAssertEqual(openPlan.name,expected)
    }

    func testTJunctionAndSegmentedHallWallSeparateRoomsRegardlessOfWallOrder() throws {
        var capture = scan(partitionLength:1)
        capture.surfaces.removeLast()
        let walls:[ScanSurface] = [
            .init(category:.wall,dimensions:SIMD3(2,2.5,0),transform:.roomPlacement(x:2,y:1.25,z:-1,yaw:.pi/2)),
            .init(category:.wall,dimensions:SIMD3(1.3,2.5,0),transform:.roomPlacement(x:0.65,y:1.25,z:-2,yaw:0)),
            .init(category:.wall,dimensions:SIMD3(2.7,2.5,0),transform:.roomPlacement(x:2.65,y:1.25,z:-2,yaw:0))]
        capture.surfaces += walls
        capture.sections = [.init(label:.bedroom,center:SIMD3(1,0,-1)),.init(label:.kitchen,center:SIMD3(3,0,-1))]
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"T junction")
        XCTAssertEqual(house.allRooms.count,3)
        XCTAssertEqual(house.allRooms.map { Polygon2D.area($0.floorPolygon) }.sorted(),[4,4,4])
        XCTAssertEqual(Set(house.allRooms.map(\.label)),[.bedroom,.kitchen,.unidentified])
        let all = house.allRooms.flatMap(\.walls)
        for wall in walls { XCTAssertTrue(all.contains { $0.id == wall.id }) }
    }

    func testNewRoomBoundariesDoNotInheritAnotherRoomsNameOrID() throws {
        let capture = scan(partitionLength:3)
        let rebuilt = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        var stored = rebuilt
        stored.stories[0].rooms.reverse()
        stored.stories[0].rooms[0].id = rebuilt.allRooms[0].id
        stored.stories[0].rooms[0].name = "Custom bedroom"
        stored.stories[0].rooms[1].id = rebuilt.allRooms[1].id
        stored.stories[0].rooms[1].name = "Custom kitchen"
        let result = HouseBuilder.retainingRoomIdentity(rebuilt,from:stored)
        XCTAssertEqual(result.allRooms[0].name,"Custom kitchen")
        XCTAssertEqual(result.allRooms[1].name,"Custom bedroom")
        XCTAssertEqual(Set(result.allRooms.map(\.id)).count,2)
        XCTAssertEqual(HouseBuilder.retainingRoomIdentity(rebuilt,from:result),result)
        var combined = stored; combined.stories[0].rooms = [stored.allRooms[0]]
        combined.stories[0].rooms[0].floorPolygon = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        combined.stories[0].rooms[0].name = "Old combined name"
        let separated = HouseBuilder.retainingRoomIdentity(rebuilt,from:combined)
        XCTAssertFalse(separated.allRooms.contains { $0.name == "Old combined name" })
        XCTAssertFalse(separated.allRooms.contains { $0.id == combined.allRooms[0].id })
    }

    func testSplitRoomStudioKeepsTVAboveFurnitureAndPreservesEditedPositions() throws {
        var capture = scan(partitionLength:3)
        let id = UUID()
        capture.objects.append(.init(id:id,category:"television",dimensions:SIMD3(1.2,0.7,0.12),transform:.roomPlacement(x:3,y:1.4,z:-1),confidence:.high))
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        let seed = SceneEditDocument.seed(house:house,source:.house,id:house.id,scans:[capture])
        let index = try XCTUnwrap(seed.objects.firstIndex { $0.sourceID == id })
        XCTAssertEqual(seed.objects[index].position.y,1.4,accuracy:0.001)
        var legacy = seed
        legacy.objects[index].position.y = legacy.objects[index].size.y/2
        let fallbackPosition = legacy.objects[index].position
        legacy.objects[index].scanReference?.position = fallbackPosition
        var edited = legacy; edited.objects[index].position.x += 0.5
        let before = edited
        edited.recoverObjectElevations(scans:[capture])
        XCTAssertEqual(edited,before)
        legacy.recoverObjectElevations(scans:[capture])
        XCTAssertEqual(legacy.objects[index].position.y,1.4,accuracy:0.001)
        let fixed = legacy; legacy.recoverObjectElevations(scans:[capture]); XCTAssertEqual(legacy,fixed)
    }

    func testDerivedRoomsPreserveEveryCapturedWallOpeningAndObject() throws {
        let capture = scan(partitionLength:3)
        var builder = FloorPlanBuilder(); builder.alignToLongestWall = false
        let original = builder.build(from:capture,name:"Original")
        let regions = RoomRegionBuilder.rooms(from:original,scan:capture)
        XCTAssertGreaterThan(regions.count,1)
        for wall in original.walls {
            let retained = regions.flatMap(\.walls).filter { $0.id == wall.id }
            XCTAssertFalse(retained.isEmpty)
            XCTAssertTrue(retained.allSatisfy { $0 == wall },"Room boundaries must not replace captured walls")
        }
        for opening in original.openings {
            let retained = regions.flatMap(\.openings).filter { $0.id == opening.id }
            XCTAssertFalse(retained.isEmpty)
            XCTAssertTrue(retained.allSatisfy { $0 == opening })
        }
        XCTAssertEqual(Set(regions.flatMap(\.objects).map(\.id)),Set(original.objects.map(\.id)))
        let graph = HouseWallGraph(house:House(name:"Derived",stories:[.init(index:0,rooms:regions)]))
        XCTAssertEqual(Set(graph.walls.flatMap(\.sourceWallIds)),Set(original.walls.map(\.id)))
        for opening in original.openings where opening.wallID != nil {
            XCTAssertTrue(graph.openingHosts.contains { $0.openingID == opening.id && !$0.wallIDs.isEmpty })
        }
    }

    func testPartitioningKeepsObservedInteriorWallAndItsWindow() throws {
        let capture = scan(partitionLength:3)
        var builder = FloorPlanBuilder(); builder.alignToLongestWall = false
        var plan = builder.build(from:capture,name:"House")
        var wall = try XCTUnwrap(plan.walls.first)
        wall.id = UUID(); wall.segment = .init(start:.init(x:0.5,y:1),end:.init(x:1.5,y:1))
        var window = try XCTUnwrap(plan.openings.first)
        window.id = UUID(); window.kind = .window; window.wallID = wall.id
        window.center = wall.segment.midpoint; window.width = 0.5; window.angle = 0
        plan.walls.append(wall); plan.openings.append(window)
        let rooms = RoomRegionBuilder.rooms(from:plan,scan:capture)
        XCTAssertEqual(rooms.count,2)
        XCTAssertEqual(rooms.flatMap(\.walls).filter { $0.id == wall.id },[wall])
        XCTAssertEqual(rooms.flatMap(\.openings).filter { $0.id == window.id },[window])
        XCTAssertEqual(rooms.reduce(0) { $0+Polygon2D.area($1.floorPolygon) },12,accuracy:0.001)
    }

    func testPartialWallAndOpenPlanLabelsDoNotInventSeparateRooms() throws {
        let house = try HouseBuilder().build(from:.init(rooms:[scan(partitionLength:1)]),name:"House")
        XCTAssertEqual(house.allRooms.count,1)
        XCTAssertEqual(RoomMeasurements(plan:house.allRooms[0]).floorArea,12,accuracy:0.001)
    }
    func testOldScanWithoutSpatialSectionsStillDecodes() throws {
        let original = SyntheticRooms.rectangularRoom().scan
        let decoded = try JSONDecoder().decode(ScanInput.self,from:JSONEncoder().encode(original))
        XCTAssertNil(decoded.sections)
        XCTAssertEqual(decoded,original)
    }
    func testUnmeasuredWallsUseSlimDisplayThickness() {
        let plan = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let graph = HouseWallGraph(house:House(room:plan))
        XCTAssertTrue(graph.walls.allSatisfy { $0.thickness == 0.10 && $0.thicknessSource == .defaultValue })
    }
    func testWallCornerKeepsEntireBillboardInsideBothWallFaces() {
        let polygon: [Point2D] = [.zero, .init(x: 4, y: 0), .init(x: 4, y: 3), .init(x: 0, y: 3)]
        let anchor = TechnicalPoint3(x: 0, y: 2.5, z: 0)
        let marker = ScanNoteRegistration.fittedMarker(anchor: anchor, polygon: polygon, ceiling: 2.5, offset: 0.28)
        let radius = Double(AnnotationPresentation.iconSize) / sqrt(2)
        XCTAssertEqual(marker.scale, 1, accuracy: 1e-6)
        XCTAssertGreaterThan(marker.point.x, radius)
        XCTAssertGreaterThan(-marker.point.z, radius)
        XCTAssertLessThanOrEqual(marker.point.y + radius, 2.500001)
    }

    func testNoteUsesItsPhysicalRoomAndKeepsVoiceOnThePinnedSurface() throws {
        let capture = scan(partitionLength:3)
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        var note = ARNote(projectID:UUID(),reference:.init(kind:.house,itemID:house.id,library:"local"),number:1,level:0,roomID:capture.id,position:.init(x:3,y:0,z:-1.5),planPosition:nil,language:"en")
        note.cameraPosition = .init(x:3,y:1.4,z:-1)
        note.audioFileName = "note.m4a"
        let registered = try XCTUnwrap(ScanNoteRegistration.registered([note],house:house,scans:[capture],singleRoom:false).first)
        XCTAssertEqual(registered.roomID,house.allRooms[1].id)
        let anchor = try XCTUnwrap(registered.displayPosition)
        let icon = try XCTUnwrap(registered.markerIconPosition)
        XCTAssertEqual(icon.x, anchor.x)
        XCTAssertEqual(icon.z, anchor.z)
        XCTAssertEqual(icon.y, anchor.y + 0.28, accuracy: 0.001)
        XCTAssertEqual(registered.displayCameraPosition?.y, 1.4)
        let title = VoiceNoteDisplayName.title(note,summary:ProjectScanSummary(house:house),locale:Locale(identifier:"en"))
        XCTAssertTrue(title.hasPrefix(house.allRooms[1].name+" · "))
        XCTAssertTrue(title.contains("6")); XCTAssertTrue(title.hasSuffix(" · 1"))
        var renamed = note; renamed.title = "Heating check"
        XCTAssertEqual(VoiceNoteDisplayName.title(renamed,summary:ProjectScanSummary(house:house),locale:Locale(identifier:"en")),"Heating check")
    }
    func testFinalCaptureResolvesTransientLiveRoomIDOnlyWithSpatialEvidence() throws {
        let capture = scan(partitionLength:3)
        let house = try HouseBuilder().build(from:.init(rooms:[capture]),name:"House")
        var note = ARNote(projectID:UUID(),reference:.init(kind:.house,itemID:house.id,library:"local"),number:1,level:0,roomID:UUID(),position:.init(x:3,y:1,z:-1),planPosition:nil,language:"en")
        note.audioFileName = "note-01.m4a"
        let original = note
        let shown = ScanNoteRegistration.registered([note],house:house,scans:[capture],singleRoom:false)
        XCTAssertEqual(ScanNoteRegistration.visible(shown,in:house).count,1)
        XCTAssertEqual(shown.first?.roomID,house.allRooms[1].id)
        XCTAssertEqual(note,original)
        note.position = .init(x:100,y:1,z:100)
        XCTAssertTrue(ScanNoteRegistration.visible(ScanNoteRegistration.registered([note],house:house,scans:[capture],singleRoom:false),in:house).isEmpty)
        note.position = original.position; note.level = 10
        XCTAssertTrue(ScanNoteRegistration.visible(ScanNoteRegistration.registered([note],house:house,scans:[capture],singleRoom:false),in:house).isEmpty)
    }

    func testPhotoAlbumsSeparateFloorsAndKeepRoomIdentityScopedToScan() throws {
        let house = try HouseBuilder().build(from:SyntheticRooms.twoStoryHouse(),name:"House")
        let ref = ProjectReference(kind:.house,itemID:house.id,library:"local")
        let assets = house.allRooms.enumerated().map { index,room in
            ProjectPhotoAsset(reference:ref,photo:SurveyPhoto(id:UUID(),roomID:room.id,number:index+1,pose:[1,0,0,0,0,1,0,0,0,0,1,0,0,1.4,0,1],timestamp:1),roomName:room.name,root:URL(fileURLWithPath:"/tmp/photos"),relativePath:"photo.jpg")
        }
        let floors = PhotoAlbumGrouping.floors(assets,summaries:[ref.id:ProjectScanSummary(house:house)],organization:[:],locale:Locale(identifier:"en"))
        let renamed = PhotoAlbumGrouping.floors(assets,summaries:[ref.id:ProjectScanSummary(house:house)],organization:[:],locale:Locale(identifier:"en"),floorNames:[0:"Entrance",1:"Office"])
        XCTAssertTrue(renamed.contains { $0.name == "Entrance" })
        XCTAssertEqual(Set(renamed.flatMap(\.photos).map(\.id)),Set(assets.map(\.id)))
        XCTAssertEqual(floors.count,2)
        XCTAssertEqual(floors.flatMap(\.rooms).count,house.allRooms.count)
        XCTAssertEqual(Set(floors.flatMap(\.photos).map(\.id)),Set(assets.map(\.id)))
    }
}
