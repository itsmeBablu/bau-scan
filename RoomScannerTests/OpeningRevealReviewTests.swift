import XCTest
import simd
@testable import RoomScanner

final class OpeningRevealReviewTests: XCTestCase {
    typealias Point = SIMD3<Float>
    private func fixture(_ category: ScanSurface.Category = .door) throws -> (OpeningRevealReview,ScanInput) {
        let scan = SyntheticRooms.rectangularRoom().scan
        let opening = try XCTUnwrap(scan.surfaces.first { $0.category == category })
        let host = try XCTUnwrap(scan.walls.first { $0.id == opening.parentID })
        return (OpeningRevealReview(target: try XCTUnwrap(.init(opening,host:host))), scan)
    }

    // Intersect real sightlines with two finished planes and their vertical
    // returns. There is no depth for a ray through the middle of the opening.
    private func observe(_ review: inout OpeningRevealReview, camera: Point, time: Double,
                         near: Float = 0.12, far: Float = -0.12, missing: Bool = false,
                         clipped: Bool = false, casing: Bool = false, sparse: Bool = false, dropout: Bool = false, pixel: Float = 0, staggered: Bool = false, taper: Float = 0, trim: Float = 0, void: Float = 0) {
        let half = review.target.opening.dimensions.x / 2
        review.observe(camera: camera, timestamp: time) { target in
            var direction = target - camera
            if pixel > 0 {
                let scale = pixel * abs(direction.z)
                direction.x = (direction.x / scale).rounded() * scale
                direction.y = (direction.y / scale).rounded() * scale
            }
            let delta: Float = target.y > 0.1 ? taper : (target.y < -0.1 ? -taper : 0)
            let faceZ = camera.z > 0 ? near + delta : far - delta
            let face = camera + direction * ((faceZ - camera.z) / direction.z)
            if abs(face.x) >= half { return face }
            let edge: Float = direction.x < 0 ? -half : half
            guard !missing || edge > 0, abs(direction.x) > 0.0001 else { return nil }
            let hit = camera + direction * ((edge - camera.x) / direction.x)
            guard hit.z >= far, hit.z <= near else { return nil }
            if staggered && hit.x * hit.y > 0.01 { return nil }
            if sparse && camera.x < 0 && abs(hit.z) < 0.08 { return nil }
            if dropout && camera.x < 0 { return nil }
            if clipped && abs(hit.z) < 0.07 { return nil }
            if void > 0 && abs(hit.z) < void/2 { return nil }
            if trim != 0 { return .init(hit.x + (camera.z > 0 ? trim : -trim),hit.y,hit.z) }
            if casing { return .init(hit.x + 0.055,hit.y,hit.z) }
            return hit
        }
    }

    func testBothFacePlanesAndFullReturnsForDoorAndWindow() throws {
        for kind in [ScanSurface.Category.door,.window] {
            var (review, scan) = try fixture(kind)
            let original = scan
            for (i,z) in [Float(1),1,-1,-1].enumerated() {
                XCTAssertNil(review.result)
                observe(&review,camera:.init(i % 2 == 0 ? -0.1 : 0.1,0,z),time:Double(i))
            }
            let result = try XCTUnwrap(review.result)
            XCTAssertEqual(result.metres,0.24,accuracy:0.0001)
            XCTAssertEqual(result.spread,0,accuracy:0.0001)
            XCTAssertEqual(scan,original)
            let room = FloorPlanBuilder().build(from:scan,name:"Review")
            let summary = OpeningRevealReview.Summary(captureID:scan.id,reviews:[result.openingID:review],scans:[scan],house:House(room:room))
            XCTAssertEqual(summary.value(for:result.openingID,in:room),result)
            var changed = room
            changed.walls[try XCTUnwrap(changed.walls.firstIndex { $0.id == result.wallID })].thicknessProvenance = .manuallyVerified
            XCTAssertNil(summary.value(for:result.openingID,in:changed))
            scan.surfaces[try XCTUnwrap(scan.surfaces.firstIndex { $0.id == result.openingID })].transform.columns.3.y += 0.1
            XCTAssertTrue(OpeningRevealReview.Summary(captureID:scan.id,reviews:[result.openingID:review],scans:[scan],house:House(room:room)).entries.isEmpty)
        }
    }

    func testMissingJambCasingOrPartialRecessIsNotThickness() throws {
        for mode in 0...3 {
            var (review, _) = try fixture(.window)
            for (i,z) in [Float(1),1,-1,-1].enumerated() {
                observe(&review,camera:.init(i % 2 == 0 ? -0.1 : 0.1,0,z),time:Double(i),
                        missing: mode == 0, clipped: mode == 1, casing: mode == 2, staggered: mode == 3)
            }
            XCTAssertTrue(review.hasBothFaces)
            XCTAssertNil(review.result)
        }
    }

    func testNoOneSidedOrRepeatedViewAndConflictsInvalidateEvidence() throws {
        var (review, _) = try fixture()
        for i in 0..<10 { observe(&review,camera:.init(Float(i)*0.04,0,1),time:Double(i)) }
        XCTAssertNil(review.result)
        for i in 10..<15 { observe(&review,camera:.init(0,0,-1),time:Double(i)) }
        XCTAssertNil(review.result)
        observe(&review,camera:.init(0.2,0,-1),time:15)
        XCTAssertNotNil(review.result)
        observe(&review,camera:.init(-0.3,0,-1),time:16,far:-0.18)
        XCTAssertTrue(review.conflict)
        XCTAssertNil(review.result)
    }

    func testTargetRequiresObservedParentAndStableGeometry() throws {
        let (review, _) = try fixture()
        var opening = review.target.opening
        let wall = review.target.host
        opening.parentID = UUID()
        XCTAssertNil(OpeningRevealReview.Target(opening,host:wall))
        opening.parentID = wall.id
        opening.confidence = .low
        XCTAssertNil(OpeningRevealReview.Target(opening,host:wall))
        opening.confidence = .high
        opening.dimensions.x += 0.1
        XCTAssertFalse(review.target.matches(try XCTUnwrap(.init(opening,host:wall))))
        opening.transform.columns.3.z += 0.15
        XCTAssertNil(OpeningRevealReview.Target(opening,host:wall))
    }

    func testOffsetThinAndThickWallsWithQuantizedSightlines() throws {
        for width: Float in [0.09, 0.115, 0.24, 0.365, 0.49] {
            for kind in [ScanSurface.Category.window,.door] {
                var (review, _) = try fixture(kind)
                // Reference plane at one face instead of the centre.
                for (i,z) in [Float(1.4),1.4,-1,-1].enumerated() {
                    observe(&review,camera:.init(i.isMultiple(of:2) ? -0.08 : 0.08,0,z),
                            time:Double(i),near:width,far:0,pixel:0.004)
                }
                XCTAssertEqual(try XCTUnwrap(review.result,"width \(width)").metres,Double(width),accuracy:0.001)
            }
        }
    }

    func testOneViewCannotBridgeMissingDepthOrHideOpposingDrift() throws {
        for mode in 0...1 {
            var (review, _) = try fixture()
            for (i,z) in [Float(1),1,-1,-1].enumerated() {
                let change: Float = mode == 1 && i.isMultiple(of:2) ? 0.015 : 0
                observe(&review,camera:.init(i.isMultiple(of:2) ? -0.1 : 0.1,0,z),time:Double(i),
                        near:0.12+change,far:-0.12+change,sparse:mode == 0)
            }
            XCTAssertTrue(review.hasBothFaces)
            XCTAssertNil(review.result)
        }
    }

    func testBetterRevisitCanReplaceDropoutWithoutCountingTwice() throws {
        var (review, scan) = try fixture(.window)
        for (i,z) in [Float(1),1,-1,-1].enumerated() {
            observe(&review,camera:.init(i.isMultiple(of:2) ? -0.1 : 0.1,0,z),time:Double(i),dropout:true)
        }
        XCTAssertNil(review.result)
        observe(&review,camera:.init(-0.1,0,1),time:5)
        XCTAssertNil(review.result)
        observe(&review,camera:.init(-0.1,0,-1),time:6)
        let result = try XCTUnwrap(review.result)
        let plan = FloorPlanBuilder().build(from:scan,name:"Review")
        let house = House(room:plan)
        let summary = OpeningRevealReview.Summary(captureID:house.id,reviews:[result.openingID:review],scans:[scan],house:house)
        let ids = [result.wallID,UUID()]
        let measurement = SharedWallMeasurement(roomIDs:[plan.id],wallIDs:ids,thickness:0.28,spread:0.01,
                                                source:.estimatedFromBothRooms,locked:false)
        var capture = NativeWallFaceReview.Capture(id:house.id,house:house,sourceWallCount:2,eligibleFaceCount:2,
            evaluations:[.init(measurement:measurement,reason:nil,sampleCount:9)])
        let check = NativeWallFaceReview.reconciled(capture,for:house,reveals:summary)
        XCTAssertEqual(check.conflicts,Set(ids))
        XCTAssertTrue(check.estimates.isEmpty)
        capture.evaluations[0].measurement.thickness = 0.245
        let agreed = NativeWallFaceReview.reconciled(capture,for:house,reveals:summary)
        XCTAssertTrue(agreed.conflicts.isEmpty)
        XCTAssertEqual(agreed.estimates[result.wallID],0.245)
    }

    func testNearCornerStationsFitShortHostAndReportActualSpread() throws {
        let (base, _) = try fixture()
        let opening = base.target.opening
        var host = base.target.host
        host.dimensions.x = opening.dimensions.x + 0.502
        host.transform = opening.transform
        var review = OpeningRevealReview(target:try XCTUnwrap(.init(opening,host:host)))
        for (i,z) in [Float(1),1,-1,-1].enumerated() {
            observe(&review,camera:.init(i.isMultiple(of:2) ? -0.1 : 0.1,0,z),time:Double(i),
                    near:i == 0 ? 0.124 : 0.116)
        }
        let value = try XCTUnwrap(review.result)
        XCTAssertEqual(value.metres,0.24,accuracy:0.0001)
        XCTAssertEqual(value.spread,0.008,accuracy:0.0001)
    }
}

extension OpeningRevealReviewTests {
    private func patchFixture() throws -> (WallPatchReview,ScanInput) {
        var scan = SyntheticRooms.rectangularRoom().scan
        scan.surfaces.removeAll { $0.category.isOpening }
        scan.objects = []
        let wall = try XCTUnwrap(scan.walls.first)
        return (try XCTUnwrap(WallPatchReview(wall)),scan)
    }

    private func measurePatch(_ review: inout WallPatchReview, front: Float = 0.12, rear: Float = -0.12,
                              slope: Float = 0, missingCenter: Bool = false, masks: [WallPatchReview.Mask] = [], repeatView: Bool = false) {
        for (i,z) in [Float(1.6),1.6,-1.6,-1.6].enumerated() {
            let camera = Point(i.isMultiple(of:2) || repeatView ? -0.15 : 0.15,0,z)
            XCTAssertNil(review.result)
            review.observe(camera:camera,timestamp:Double(i),masks:masks) { point in
                if missingCenter && point.x == 0 && point.y == 0 { return nil }
                let ray = point-camera
                let tilt: Float = z > 0 ? slope : 0
                let distance = ((z > 0 ? front : rear) + tilt*camera.x - z)/(ray.z - tilt*ray.x)
                var p = camera + ray*distance
                if p.x > 0.35 && p.y > 0.35 { p.z += 0.04 }
                return p
            }
        }
    }

    func testDirectWallPatchRejectsOneSidedRepeatedTaperedAndUnanchoredPlanes() throws {
        var (base,_) = try patchFixture()
        var copy = base
        measurePatch(&copy,repeatView:true)
        XCTAssertNil(copy.result)
        copy = base
        measurePatch(&copy,slope:0.029)
        XCTAssertNil(copy.result)
        copy = base
        measurePatch(&copy,front:0.25,rear:-0.10)
        XCTAssertNil(copy.result)
        measurePatch(&base,front:0.175,rear:0)
        XCTAssertEqual(try XCTUnwrap(base.result).metres,0.175,accuracy:0.0001)
        base.observe(camera:.init(0.45,0,1.6),timestamp:5) { .init($0.x,$0.y,0.21) }
        XCTAssertTrue(base.conflict)
        XCTAssertNil(base.result)
    }

    func testDirectWallPatchExcludesFurnitureAndRechecksFinalGeometry() throws {
        var (base,scan) = try patchFixture()
        var masked = base
        let mask = WallPatchReview.Mask(local:matrix_identity_float4x4,half:.init(0.5,0.6,0.2),opening:false)
        measurePatch(&masked,masks:[mask])
        XCTAssertNil(masked.result)
        measurePatch(&base)
        let value = try XCTUnwrap(base.result)
        XCTAssertEqual(value.metres,0.24,accuracy:0.0001)
        let plan = FloorPlanBuilder().build(from:scan,name:"Patch")
        let id = base.wall.id
        func summary() -> OpeningRevealReview.Summary {
            .init(captureID:scan.id,reviews:[:],scans:[scan],house:House(room:plan),wallReviews:[id:base])
        }
        XCTAssertEqual(summary().patch(for:id,in:plan),value)
        var changed = plan
        changed.walls[try XCTUnwrap(changed.walls.firstIndex { $0.id == id })].thicknessProvenance = .manuallyVerified
        XCTAssertNil(summary().patch(for:id,in:changed))
        var intervening = base.wall
        intervening.id = UUID()
        scan.surfaces.append(intervening)
        XCTAssertNil(summary().patch(for:id,in:plan))
        scan.surfaces.removeLast()
        scan.surfaces.append(.init(category:.window,dimensions:.init(1,1,0),transform:base.wall.transform,parentID:id))
        XCTAssertNil(summary().patch(for:id,in:plan))
        var moved = base.wall
        moved.transform.columns.3.x += 0.05
        XCTAssertFalse(base.matches(moved))
    }
}

extension OpeningRevealReviewTests {
    func testHeightSpecificFaceChecksDoNotAverageAwayTaper() throws {
        for kind in [ScanSurface.Category.door,.window] {
            for taper: Float in [0.003,0.007] {
                var (review,_) = try fixture(kind)
                for (i,z) in [Float(1),1,-1,-1].enumerated() {
                    observe(&review,camera:.init(i.isMultiple(of:2) ? -0.1 : 0.1,0,z),
                            time:Double(i),taper:taper)
                }
                XCTAssertTrue(review.hasBothFaces)
                if taper > 0.005 {
                    XCTAssertNil(review.result)
                } else {
                    let result = try XCTUnwrap(review.result)
                    XCTAssertEqual(result.metres,0.24,accuracy:0.0001)
                    XCTAssertEqual(result.spread,0.012,accuracy:0.0001)
                }
            }
        }
    }

    func testAimedPatchBesideOpeningUsesSameSiteFromBothSides() throws {
        let (base,_) = try patchFixture()
        var wall = base.wall
        wall.dimensions.x = 4
        wall.transform = matrix_identity_float4x4
        let opening = ScanSurface(category:.door,dimensions:.init(0.92,2,0),
                                  transform:wall.transform,parentID:wall.id)
        var scan = ScanInput(surfaces:[wall,opening])
        var camera = matrix_identity_float4x4
        camera.columns.3 = SIMD4(1.23,0,1.6,1)
        var review = try XCTUnwrap(WallPatchReview.aimed(at:wall,camera:camera))
        XCTAssertEqual(review.offset,1.25)
        camera.columns.0.x = -1
        camera.columns.2.z = -1
        camera.columns.3.z = -1.6
        let opposite = try XCTUnwrap(WallPatchReview.aimed(at:wall,camera:camera))
        XCTAssertEqual(review.transform,opposite.transform)
        measurePatch(&review,missingCenter:true,masks:review.masks(in:scan))
        let value = try XCTUnwrap(review.result)
        XCTAssertEqual(value.metres,0.24,accuracy:0.0001)
        XCTAssertEqual(value.distanceFromNearEnd,0.75)
        XCTAssertTrue(review.clear(in:scan))
        scan.surfaces[1].transform.columns.3.x = 1.25
        XCTAssertFalse(review.clear(in:scan))
        XCTAssertNil(WallPatchReview(wall,offset:1.5))
        camera.columns.3.x = 4
        XCTAssertNil(WallPatchReview.aimed(at:wall,camera:camera))
    }

    func testInAndOutMotionAloneCannotConfirmEitherFace() throws {
        var (patch,_) = try patchFixture()
        var (door,_) = try fixture()
        for (i,z) in [Float(1),1.4,-1,-1.4].enumerated() {
            let camera = Point(0,0,z)
            observe(&door,camera:camera,time:Double(i))
            patch.observe(camera:camera,timestamp:Double(i)) { point in
                .init(point.x,point.y,z > 0 ? 0.12 : -0.12)
            }
        }
        XCTAssertTrue(patch.hasEvidence)
        XCTAssertEqual(patch.completedSides,0)
        XCTAssertFalse(door.hasBothFaces)
        XCTAssertNil(patch.result)
        XCTAssertNil(door.result)
    }
}

extension OpeningRevealReviewTests {
    func testOffsetTrimAndNarrowMissingRevealBandCannotBridgeFaces() throws {
        for kind in [ScanSurface.Category.door,.window] {
            for mode in 0...2 {
                var (review,_) = try fixture(kind)
                for (i,z) in [Float(1),1,-1,-1].enumerated() {
                    observe(&review,camera:.init(i.isMultiple(of:2) ? -0.1 : 0.1,0,z),
                            time:Double(i),trim:mode == 0 ? 0.016 : 0.003,void:mode == 1 ? 0.04 : 0)
                }
                XCTAssertTrue(review.hasBothFaces)
                if mode == 2 {
                    XCTAssertEqual(try XCTUnwrap(review.result).metres,0.24,accuracy:0.0001)
                } else {
                    XCTAssertNil(review.result)
                }
            }
        }
    }

    func testLongerWallKeepsOriginalSiteAndUpdatesEndDistanceWithoutDrift() throws {
        let (base,_) = try patchFixture()
        var wall = base.wall
        wall.transform = matrix_identity_float4x4
        wall.dimensions.x = 4
        var review = try XCTUnwrap(WallPatchReview(wall,offset:1.25))
        measurePatch(&review)
        var longer = wall
        longer.dimensions.x = 5
        longer.transform.columns.3.x = 0.5
        let updated = try XCTUnwrap(review.updated(for:longer))
        XCTAssertEqual(updated.transform,review.transform)
        XCTAssertEqual(try XCTUnwrap(updated.result).distanceFromNearEnd,1.75,accuracy:0.0001)
        XCTAssertEqual(updated.result?.metres,review.result?.metres)
        longer.transform.columns.3.z = 0.009
        let shifted = try XCTUnwrap(updated.updated(for:longer))
        longer.transform.columns.3.z = 0.018
        XCTAssertFalse(shifted.matches(longer))
        longer.transform.columns.3.z = 0
        longer.transform.columns.3.x = 0.6
        XCTAssertFalse(updated.matches(longer))
        longer = wall
        longer.transform.columns.0.x = -1
        longer.transform.columns.2.z = -1
        XCTAssertFalse(review.matches(longer))
    }

    func testStableOpeningRemainsBoundAsHostExtendsOnlyAlongItsPlane() throws {
        let (base,_) = try fixture(.window)
        var host = base.target.host
        host.dimensions.x += 1.2
        host.transform.columns.3 += host.transform.columns.0 * 0.6
        XCTAssertTrue(base.target.matches(try XCTUnwrap(.init(base.target.opening,host:host))))
        host.transform.columns.3 += host.transform.columns.2 * 0.02
        XCTAssertFalse(base.target.matches(try XCTUnwrap(.init(base.target.opening,host:host))))
    }
}
