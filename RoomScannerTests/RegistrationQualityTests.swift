import XCTest
@testable import RoomScanner

final class RegistrationQualityTests:XCTestCase {
    func testRepeatedCorrespondencesCannotDiluteResidualsOrInflateEvidenceCount() throws {
        let matches = [RoomFeatureAlignment.Match(local:.zero,floor:.zero),
            .init(local:.init(x:2,y:0),floor:.init(x:2,y:0)),
            .init(local:.init(x:0,y:2),floor:.init(x:0.06,y:2))]
        let baseline = try XCTUnwrap(RegistrationQuality.report(matches:matches,transform:.identity))
        let repeated = matches+Array(repeating:matches[0],count:100)
        XCTAssertEqual(RegistrationQuality.report(matches:repeated,transform:.identity),baseline)
        XCTAssertEqual(baseline.count,3)
        XCTAssertEqual(baseline.rms,0.06/sqrt(3),accuracy:1e-10)
        XCTAssertFalse(baseline.eligibleForThickness)
    }
    func testConflictingOneToManyFeatureAssociationsNeverQualifyForThickness() {
        let matches = [Point2D.zero,.init(x:2,y:0),.init(x:0,y:2)].map {RoomFeatureAlignment.Match(local:$0,floor:$0)}
        XCTAssertNil(RegistrationQuality.report(matches:matches+[.init(local:.zero,floor:.init(x:0.001,y:0))],transform:.identity))
        XCTAssertNil(RegistrationQuality.report(matches:matches+[.init(local:.init(x:0.001,y:0),floor:.zero)],transform:.identity))
        XCTAssertNil(RegistrationQuality.report(matches:Array(repeating:matches[0],count:10),transform:.identity))
    }
    func testRigidRecoveryWithInjectedNoiseKeepsLengthsAndReportsActualResiduals() throws {
        let points:[Point2D] = [.zero,.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        let transform = Transform2D(translation:.init(x:5,y:-2),rotation:0.35)
        for noise in [0.01,0.03,0.05] {
            let matches = points.enumerated().map { index,point in
                RoomFeatureAlignment.Match(local:point,floor:transform.apply(point)+Point2D(x:index%2 == 0 ? noise : -noise,y:index < 2 ? noise : -noise))
            }
            let result = try RoomFeatureAlignment.solve(matches)
            let quality = try XCTUnwrap(RegistrationQuality.report(matches:matches,transform:result.transform))
            XCTAssertEqual(quality.rms,result.rmsResidual,accuracy:1e-10)
            XCTAssertEqual(quality.maximum,result.maximumResidual,accuracy:1e-10)
            for point in points { XCTAssertLessThanOrEqual(result.transform.apply(point).distance(to:transform.apply(point)),noise*2) }
            XCTAssertEqual(result.transform.apply(points[0]).distance(to:result.transform.apply(points[2])),5,accuracy:1e-10)
        }
    }
    func testFieldLengthChecksUseRoomAndWallIDsAndNeverScaleThePlan() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let wall = try XCTUnwrap(room.walls.first)
        let field = FieldWallLength(wallID:wall.id,metres:wall.length+0.06)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[],fieldWallLengths:[field])
        let original = floor,checks = RegistrationQuality.lengthChecks(floor)
        XCTAssertEqual(checks.count,1)
        XCTAssertEqual(checks.first?.roomID,room.id);XCTAssertEqual(checks.first?.wallID,wall.id)
        XCTAssertEqual(try XCTUnwrap(checks.first).signedDifference,-0.06,accuracy:1e-10)
        XCTAssertEqual(try XCTUnwrap(checks.first).relativeDifference,-0.06/field.metres,accuracy:1e-10)
        XCTAssertEqual(floor,original)
        XCTAssertTrue(try XCTUnwrap(RegistrationQuality.lengthLines(floor,locale:Locale(identifier:"en")).first).contains(room.id.uuidString))
    }
    func testTwoPointsAndCollinearRedundancyStayWeakEvenWithZeroResidual() throws {
        let matches = [Point2D.zero,.init(x:1,y:0),.init(x:2,y:0)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
        for values in [Array(matches.prefix(2)),matches] {
            let quality = try XCTUnwrap(RegistrationQuality.report(matches:values,transform:.identity))
            XCTAssertEqual(quality.evidence,.weak);XCTAssertFalse(quality.eligibleForThickness)
        }
    }
    func testResidualThresholdsReportNoiseWithoutChangingGeometryOrClaimingAccuracy() throws {
        let points:[Point2D] = [.zero,.init(x:2,y:0),.init(x:2,y:2),.init(x:0,y:2)]
        let transform = Transform2D(translation:.init(x:4,y:3),rotation:0.4)
        for noise in [0.01,0.03,0.05,0.07,0.12] {
            let matches = points.map { RoomFeatureAlignment.Match(local:$0,floor:transform.apply($0)+Point2D(x:noise,y:0)) }
            let quality = try XCTUnwrap(RegistrationQuality.report(matches:matches,transform:transform))
            XCTAssertEqual(quality.maximum,noise,accuracy:1e-10)
            XCTAssertEqual(quality.rms,noise,accuracy:1e-10)
            XCTAssertEqual(quality.evidence,noise > 0.1 ? .inconsistent : .redundant)
            XCTAssertEqual(quality.residualWarning,noise > 0.05)
            if noise < 0.03 { XCTAssertTrue(quality.eligibleForThickness) }
            if noise > 0.03 { XCTAssertFalse(quality.eligibleForThickness) }
            XCTAssertEqual(matches.map(\.local),points)
        }
    }
    func testWellSpreadEvidenceDoesNotDependOnPointEntryOrder() throws {
        let matches = [Point2D.zero,.init(x:2,y:0),.init(x:0,y:2)].map { RoomFeatureAlignment.Match(local:$0,floor:$0) }
        XCTAssertEqual(RegistrationQuality.report(matches:matches,transform:.identity),RegistrationQuality.report(matches:Array(matches.reversed()),transform:.identity))
        XCTAssertTrue(try XCTUnwrap(RegistrationQuality.report(matches:matches,transform:.identity)).eligibleForThickness)
    }
}
