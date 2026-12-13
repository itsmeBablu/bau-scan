import XCTest
@testable import RoomScanner

final class JointRoomPlacementTests:XCTestCase {
    func testThirtyRoomChainRecoversLargeRigidPosesFromConfirmedFeatures() throws {
        let ids = (0..<30).map { String(format:"%02d",$0) }
        let groups = ids.map { JointRoomPlacement.Group(id:$0,roomIDs:[],house:House(name:$0,stories:[])) }
        let original = ids.indices.map { Transform2D(translation:.init(x:Double($0)*7,y:Double($0%5)*2),rotation:Double($0)*0.11) }
        let constraints = (0..<29).map { i in JointRoomPlacement.Constraint(first:ids[i],second:ids[i+1],pairs:points.map { .init(first:original[i].apply($0),second:original[i+1].apply($0)) }) }
        let record = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:ids[0])
        XCTAssertEqual(record.corrections[ids[0]],.identity)
        XCTAssertLessThan(record.maximumResidual,1e-7)
        for i in ids.indices {
            let pose = try XCTUnwrap(record.corrections[ids[i]])
            for point in points { XCTAssertLessThan(pose.apply(original[i].apply(point)).distance(to:point),1e-7) }
        }
        let reversed = try JointRoomPlacement.solve(groups:Array(groups.reversed()),constraints:Array(constraints.reversed()),anchor:ids[0])
        for i in ids.indices {
            let pose = try XCTUnwrap(reversed.corrections[ids[i]])
            for point in points { XCTAssertLessThan(pose.apply(original[i].apply(point)).distance(to:point),1e-7) }
        }
        XCTAssertNil(record.accuracyMm)
    }
    func testThirtyRoomNoisyLoopDistributesClosureErrorWithoutScaling() throws {
        let ids = (0..<30).map { String(format:"%02d",$0) }
        let groups = ids.map { JointRoomPlacement.Group(id:$0,roomIDs:[],house:House(name:$0,stories:[])) }
        var constraints = (0..<29).map { link(ids[$0],ids[$0+1],.zero,.zero) }
        constraints.append(link(ids[29],ids[0],.zero,.init(x:0.03,y:0)))
        let record = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:ids[0])
        XCTAssertEqual(record.corrections[ids[0]],.identity)
        // Thirty equal-weight connections distribute the 30mm closure mismatch
        // to 1mm per edge. This is a synthetic residual, not field accuracy.
        XCTAssertEqual(record.maximumResidual,0.001,accuracy:1e-7)
        for (index,id) in ids.enumerated() {
            let pose = try XCTUnwrap(record.corrections[id])
            XCTAssertEqual(pose.translation.x,Double(index)*0.001,accuracy:1e-7)
            XCTAssertEqual(pose.translation.y,0,accuracy:1e-7)
            XCTAssertEqual(pose.rotation,0,accuracy:1e-7)
            XCTAssertEqual(pose.apply(points[1]).distance(to:pose.apply(points[0])),1,accuracy:1e-10)
        }
        try JointRoomPlacement.validate(record,allowedKeys:Set(ids))
        XCTAssertNil(record.accuracyMm)
        // Same loop with large source translations and arbitrary orientations:
        // this forces simultaneous rotation/translation Jacobians to cooperate.
        let source = ids.indices.map { Transform2D(translation:.init(x:$0 == 0 ? 0 : 50_000+Double($0)*7,y:$0 == 0 ? 0 : -40_000+Double($0%5)*2),rotation:Double($0)*0.11) }
        var transformed = (0..<29).map { i in JointRoomPlacement.Constraint(first:ids[i],second:ids[i+1],pairs:points.map { .init(first:source[i].apply($0),second:source[i+1].apply($0)) }) }
        transformed.append(.init(first:ids[29],second:ids[0],pairs:points.map { .init(first:source[29].apply($0),second:$0 + .init(x:0.03,y:0)) }))
        let rotated = try JointRoomPlacement.solve(groups:groups,constraints:transformed,anchor:ids[0])
        XCTAssertEqual(rotated.maximumResidual,0.001,accuracy:1e-7)
        for (index,id) in ids.enumerated() {
            let pose = try XCTUnwrap(rotated.corrections[id])
            for point in points {
                XCTAssertLessThan(pose.apply(source[index].apply(point)).distance(to:point + .init(x:Double(index)*0.001,y:0)),1e-7)
            }
        }
        let reversed = try JointRoomPlacement.solve(groups:Array(groups.reversed()),constraints:Array(transformed.reversed()),anchor:ids[0])
        XCTAssertEqual(reversed.maximumResidual,rotated.maximumResidual,accuracy:1e-7)
        for (index,id) in ids.enumerated() {
            for point in points {
                let observed = source[index].apply(point)
                XCTAssertLessThan(try XCTUnwrap(reversed.corrections[id]).apply(observed).distance(to:XCTUnwrap(rotated.corrections[id]).apply(observed)),1e-7)
            }
        }
    }
    private let points:[Point2D] = [.zero,.init(x:1,y:0),.init(x:0,y:1)]
    private var groups:[JointRoomPlacement.Group] {
        ["a","b","c"].map { .init(id:$0,roomIDs:[],house:House(name:$0,stories:[])) }
    }
    private func link(_ first:String,_ second:String,_ a:Point2D,_ b:Point2D) -> JointRoomPlacement.Constraint {
        .init(first:first,second:second,pairs:points.map { .init(first:$0+a,second:$0+b) })
    }
    func testJointLoopAlignsThreeSourcesWithoutScalingAndKeepsAnchorFixed() throws {
        let b = Point2D(x:10,y:2),c = Point2D(x:-5,y:7)
        let constraints = [link("a","b",.zero,b),link("b","c",b,c),link("a","c",.zero,c)]
        let result = try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:"a")
        XCTAssertEqual(result.corrections["a"],.identity)
        XCTAssertLessThan(result.maximumResidual,0.000001)
        for point in points {
            XCTAssertLessThan(try XCTUnwrap(result.corrections["b"]).apply(point+b).distance(to:point),0.000001)
            XCTAssertLessThan(try XCTUnwrap(result.corrections["c"]).apply(point+c).distance(to:point),0.000001)
        }
        XCTAssertNil(result.accuracyMm)
        XCTAssertEqual(try JointRoomPlacement.solve(groups:groups,constraints:constraints,anchor:"a"),result)
    }
    func testDisconnectedAndConflictingCyclesRequireReview() {
        XCTAssertThrowsError(try JointRoomPlacement.solve(groups:groups,constraints:[link("a","b",.zero,.zero)],anchor:"a"))
        let conflict = [link("a","b",.zero,.zero),link("b","c",.zero,.zero),link("a","c",.zero,.init(x:2,y:0))]
        XCTAssertThrowsError(try JointRoomPlacement.solve(groups:groups,constraints:conflict,anchor:"a"))
    }
    func testContinuousHouseRoomsCanCorrectPlacementWithoutChangingLocalDimensions() throws {
        var first = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First")
        var second = first;second.id = UUID();second.name = "Second"
        first.transform = .identity;second.transform = .init(translation:.init(x:10,y:2),rotation:0)
        let house = House(name:"House",stories:[.init(index:0,rooms:[first,second])])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[.init(kind:.house,itemID:house.id,library:"local")])
        let groups = try JointRoomPlacement.groups(floor)
        let a = "room:"+first.id.uuidString,b = "room:"+second.id.uuidString
        let constraint = link(a,b,.zero,second.transform.translation)
        let record = try JointRoomPlacement.solve(groups:groups,constraints:[constraint],anchor:a)
        let adjusted = try JointRoomPlacement.applying(record,to:floor)
        let corrected = try XCTUnwrap(adjusted.house.allRooms.first(where:{$0.id == second.id}))
        XCTAssertLessThan(corrected.transform.translation.length,0.000001)
        XCTAssertEqual(corrected.walls,second.walls)
        XCTAssertEqual(corrected.floorPolygon,second.floorPolygon)
        XCTAssertEqual(corrected.ceilingHeight,second.ceilingHeight)
        XCTAssertEqual(floor.house.allRooms[1].transform,second.transform)
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[adjusted],unresolved:[]).validate()
    }
}

extension JointRoomPlacementTests {
    func testAddingCaptureCannotReviveHistoricalIndependentRegistration() throws {
        let first = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First")
        var second = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Second")
        second.transform = .init(translation:.init(x:10,y:2),rotation:0)
        let a = ProjectReference(kind:.room,itemID:first.id,library:"local"),b = ProjectReference(kind:.room,itemID:second.id,library:"local")
        let matches = points.map { RoomFeatureAlignment.Match(local:$0,floor:second.transform.apply($0)) }
        let fit = try RoomFeatureAlignment.solve(matches)
        let registration = RoomFeatureAlignment.Record(source:b,roomIDs:[second.id],matches:matches,transform:fit.transform,maximumResidual:fit.maximumResidual)
        let house = House(name:"Floor",stories:[.init(index:0,rooms:[first,second])])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[a,b],roomRegistrations:[registration])
        XCTAssertTrue(RegistrationQuality.rooms(floor).first(where:{$0.id == second.id})?.registration?.eligibleForThickness == true)
        let groups = try JointRoomPlacement.groups(floor)
        let record = try JointRoomPlacement.solve(groups:groups,constraints:[link(a.id,b.id,.zero,second.transform.translation)],anchor:a.id)
        let settled = try JointRoomPlacement.applying(record,to:floor)
        XCTAssertNil(RegistrationQuality.rooms(settled).first(where:{$0.id == second.id})?.registration)
        let third = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Third")
        let c = ProjectReference(kind:.room,itemID:third.id,library:"local")
        let incomingMatches = points.map { RoomFeatureAlignment.Match(local:$0,floor:$0 + .init(x:20,y:5)) }
        let appended = try ProjectFloorAssembly.addingAlignedCapture(House(room:third),reference:c,matches:incomingMatches,to:settled)
        XCTAssertEqual(appended.jointPlacement,record)
        XCTAssertEqual(appended.house.allRooms.filter {$0.id != third.id},settled.house.allRooms)
        XCTAssertEqual(appended.roomRegistrations?.first(where:{$0.source == b}),registration)
        XCTAssertNil(RegistrationQuality.rooms(appended).first(where:{$0.id == second.id})?.registration)
        XCTAssertFalse(RegistrationQuality.rooms(appended).first(where:{$0.id == second.id})?.jointResiduals.isEmpty ?? true)
        XCTAssertNil(appended.jointPlacement?.accuracyMm)
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[appended],unresolved:[]).validate()
    }
}

extension JointRoomPlacementTests {
    private func connectionFixture() throws -> (ProjectLayoutRevision.Floor,JointRoomPlacement.Group,JointRoomPlacement.Group) {
        let first = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First")
        var second = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Second")
        second.transform = .init(translation:.init(x:10,y:2),rotation:0.3)
        let house = House(name:"Fixture",stories:[.init(index:0,rooms:[first,second])])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[.init(kind:.house,itemID:house.id,library:"local")])
        let groups = try JointRoomPlacement.groups(floor)
        return (floor,try XCTUnwrap(groups.first(where:{$0.roomIDs.contains(first.id)})),try XCTUnwrap(groups.first(where:{$0.roomIDs.contains(second.id)})))
    }
    func testSuggestedConnectionsFeedJointSolveAndEquivalentReapplyDoesNotMoveRoomsAgain() throws {
        let (floor,a,b) = try connectionFixture()
        let discovered = try JointRoomPlacement.discoverConnections(first:a,second:b)
        let proposed = try XCTUnwrap(discovered.proposals.first)
        XCTAssertGreaterThanOrEqual(proposed.supportingCorners,1)
        XCTAssertEqual(floor.house.allRooms,a.house.allRooms+b.house.allRooms)
        let record = try JointRoomPlacement.solve(groups:[a,b],constraints:[proposed.constraint],anchor:a.id)
        let adjusted = try JointRoomPlacement.applying(record,to:floor)
        let corrected = try XCTUnwrap(adjusted.house.allRooms.first(where:{b.roomIDs.contains($0.id)}))
        XCTAssertEqual(corrected.walls,b.house.allRooms[0].walls)
        XCTAssertEqual(corrected.openings,b.house.allRooms[0].openings)
        XCTAssertEqual(corrected.floorPolygon,b.house.allRooms[0].floorPolygon)
        // The captured synthetic surface coordinates pass through Float32.
        XCTAssertLessThan(corrected.transform.translation.length,1e-6)
        XCTAssertLessThan(abs(corrected.transform.rotation),1e-6)
        XCTAssertNil(record.accuracyMm)
        XCTAssertEqual(try JointRoomPlacement.applying(record,to:adjusted),adjusted)
        var reordered = proposed.constraint;reordered.pairs.reverse()
        let repeated = try JointRoomPlacement.solve(groups:try JointRoomPlacement.groups(adjusted),constraints:[reordered],anchor:a.id)
        XCTAssertEqual(try JointRoomPlacement.applying(repeated,to:adjusted),adjusted)
        let reversed = JointRoomPlacement.Constraint(first:b.id,second:a.id,pairs:proposed.constraint.pairs.map {.init(first:$0.second,second:$0.first)})
        let reverseRecord = try JointRoomPlacement.solve(groups:try JointRoomPlacement.groups(adjusted),constraints:[reversed],anchor:a.id)
        XCTAssertEqual(try JointRoomPlacement.applying(reverseRecord,to:adjusted),adjusted)
    }
    func testValidAcceptedHistoricalPoseIsNotReoptimizedWhenReopenedOrReapplied() throws {
        let (floor,a,b) = try connectionFixture()
        let constraint = try XCTUnwrap(JointRoomPlacement.discoverConnections(first:a,second:b).proposals.first).constraint
        var historical = try JointRoomPlacement.solve(groups:[a,b],constraints:[constraint],anchor:a.id)
        historical.corrections[b.id]?.translation.x += 0.002
        historical.maximumResidual = constraint.pairs.map { pair in
            (historical.corrections[a.id] ?? .identity).apply(pair.first).distance(to:(historical.corrections[b.id] ?? .identity).apply(pair.second))
        }.max() ?? .infinity
        try JointRoomPlacement.validate(historical,allowedKeys:[a.id,b.id])
        var accepted = floor
        for si in accepted.house.stories.indices { for ri in accepted.house.stories[si].rooms.indices {
            let original = accepted.house.stories[si].rooms[ri]
            let key = a.roomIDs.contains(original.id) ? a.id : b.id
            let pose = try XCTUnwrap(historical.corrections[key])
            accepted.house.stories[si].rooms[ri].transform = .init(translation:pose.apply(original.transform.translation),rotation:pose.rotation+original.transform.rotation)
        } }
        accepted.jointPlacement = historical
        let bytes = try RoomPackage.encoder.encode(accepted)
        let reopened = try RoomPackage.decoder.decode(ProjectLayoutRevision.Floor.self,from:bytes)
        XCTAssertEqual(reopened,accepted)
        XCTAssertEqual(try JointRoomPlacement.applying(historical,to:reopened),accepted)
        XCTAssertEqual(try RoomPackage.encoder.encode(reopened),bytes)
        try ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[reopened],unresolved:[]).validate()
    }
    func testConnectionValidationRejectsDuplicateUnsupportedAndWrongSourcePoints() throws {
        let (_,a,b) = try connectionFixture()
        let found = try XCTUnwrap(JointRoomPlacement.discoverConnections(first:a,second:b).proposals.first)
        let first = found.constraint.pairs.map(\.first),second = found.constraint.pairs.map(\.second)
        XCTAssertNoThrow(try JointRoomPlacement.makeConstraint(first:a,second:b,firstPoints:first,secondPoints:second))
        XCTAssertThrowsError(try JointRoomPlacement.makeConstraint(first:a,second:b,firstPoints:[first[0],first[0]],secondPoints:[second[0],second[0]]))
        XCTAssertThrowsError(try JointRoomPlacement.makeConstraint(first:a,second:b,firstPoints:first,secondPoints:Array(second.dropLast())))
        XCTAssertThrowsError(try JointRoomPlacement.makeConstraint(first:a,second:b,firstPoints:[.init(x:999_999,y:0),first[1]],secondPoints:Array(second.prefix(2))))
        XCTAssertThrowsError(try JointRoomPlacement.makeConstraint(first:a,second:a,firstPoints:first,secondPoints:second))
        XCTAssertThrowsError(try JointRoomPlacement.discoverConnections(first:a,second:a))
        var noDoorA = a,noDoorB = b
        for i in noDoorA.house.stories[0].rooms.indices { noDoorA.house.stories[0].rooms[i].openings = [] }
        for i in noDoorB.house.stories[0].rooms.indices { noDoorB.house.stories[0].rooms[i].openings = [] }
        XCTAssertTrue(try JointRoomPlacement.discoverConnections(first:noDoorA,second:noDoorB).proposals.isEmpty)
    }
    func testConnectionIdentityIgnoresSelectionOrderAndDirection() throws {
        let (_,a,b) = try connectionFixture()
        let constraint = try XCTUnwrap(JointRoomPlacement.discoverConnections(first:a,second:b).proposals.first).constraint
        var reordered = constraint;reordered.pairs.reverse()
        XCTAssertTrue(JointRoomPlacement.sameConnection(constraint,reordered))
        var reversed = JointRoomPlacement.Constraint(first:constraint.second,second:constraint.first,pairs:constraint.pairs.map {.init(first:$0.second,second:$0.first)})
        XCTAssertTrue(JointRoomPlacement.sameConnection(constraint,reversed))
        reversed.pairs[0].first.x += 0.1
        XCTAssertFalse(JointRoomPlacement.sameConnection(constraint,reversed))
    }
}

extension JointRoomPlacementTests {
    func testStoredJointProofRejectsForgedPosesResidualsAndDisconnectedNodes() throws {
        let (_,a,b) = try connectionFixture()
        let constraint = try XCTUnwrap(JointRoomPlacement.discoverConnections(first:a,second:b).proposals.first).constraint
        let record = try JointRoomPlacement.solve(groups:[a,b],constraints:[constraint],anchor:a.id)
        let allowed:Set<String> = [a.id,b.id,"disconnected"]
        XCTAssertNoThrow(try JointRoomPlacement.validate(record,allowedKeys:allowed))
        var forged = record;forged.corrections[b.id]?.translation.x += 1
        XCTAssertThrowsError(try JointRoomPlacement.validate(forged,allowedKeys:allowed))
        forged = record;forged.maximumResidual = 0.05
        XCTAssertThrowsError(try JointRoomPlacement.validate(forged,allowedKeys:allowed))
        forged = record;forged.corrections["disconnected"] = .identity
        XCTAssertThrowsError(try JointRoomPlacement.validate(forged,allowedKeys:allowed))
        forged = record;forged.constraints[0].pairs = [.init(first:.zero,second:.zero),.init(first:.zero,second:.zero)]
        XCTAssertThrowsError(try JointRoomPlacement.validate(forged,allowedKeys:allowed))
    }
}
