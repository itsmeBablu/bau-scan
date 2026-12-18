import XCTest
@testable import RoomScanner

final class NativeWallFaceReviewTests:XCTestCase {
    private func structure(gap:Double = 0.24,upperFloor:Float = 0) -> StructureInput {
        .init(rooms:[
            SyntheticRooms.rectangularRoom(origin:.zero,width:4,depth:3),
            SyntheticRooms.rectangularRoom(origin:.init(x:4+gap,y:0),width:3,depth:3,floorY:upperFloor)
        ])
    }
    func testOriginalOpposingFacesProduceReviewEstimateWithoutChangingStoredWidths() throws {
        let original = structure(),before = original
        let report = try NativeWallFaceReview.review(originalSharedFrame:original)
        let estimate = try XCTUnwrap(report.estimates.first)
        XCTAssertEqual(try XCTUnwrap(estimate.thickness),0.24,accuracy:1e-5)
        XCTAssertEqual(estimate.source,.estimatedFromBothRooms)
        XCTAssertFalse(estimate.locked)
        XCTAssertEqual(Set(estimate.roomIDs).count,2);XCTAssertEqual(Set(estimate.wallIDs).count,2)
        XCTAssertTrue(report.house.allRooms.flatMap(\.walls).allSatisfy {$0.thickness == FloorPlan.defaultWallThickness && $0.thicknessProvenance == nil})
        XCTAssertEqual(original,before)
    }
    func testSingleSidedDifferentStoreysAndRepeatedSurfaceIDsDoNotProduceThickness() throws {
        var single = structure();single.rooms.removeLast()
        XCTAssertTrue(try NativeWallFaceReview.review(originalSharedFrame:single).estimates.isEmpty)
        XCTAssertTrue(try NativeWallFaceReview.review(originalSharedFrame:structure(upperFloor:3)).estimates.isEmpty)
        var repeated = structure()
        let first = try XCTUnwrap(repeated.rooms[0].surfaces.indices.first { repeated.rooms[0].surfaces[$0].category == .wall && abs(repeated.rooms[0].surfaces[$0].transform.translation.x-4)<0.001 })
        let second = try XCTUnwrap(repeated.rooms[1].surfaces.indices.first { repeated.rooms[1].surfaces[$0].category == .wall && abs(repeated.rooms[1].surfaces[$0].transform.translation.x-4.24)<0.001 })
        repeated.rooms[1].surfaces[second].id = repeated.rooms[0].surfaces[first].id
        XCTAssertTrue(try NativeWallFaceReview.review(originalSharedFrame:repeated).estimates.isEmpty)
    }
    func testOriginalFrameProofCannotBeBorrowedAcrossCaptures() {
        let id = UUID()
        var a = SharedWallEstimator.Face(roomID:UUID(),wallID:UUID(),segment:.init(start:.zero,end:.init(x:4,y:0)),inward:.init(x:0,y:-1),bottom:0,top:2.5,openings:[],independentlyRegistered:false,registrationResidual:.infinity,originalCaptureID:id)
        var b = a;b.roomID = UUID();b.wallID = UUID();b.segment = .init(start:.init(x:0,y:0.24),end:.init(x:4,y:0.24));b.inward = .init(x:0,y:1)
        XCTAssertNil(SharedWallEstimator.evaluate(a,b).reason)
        b.originalCaptureID = UUID()
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b).reason,.notIndependent)
        a.originalCaptureID = nil;b.originalCaptureID = nil
        XCTAssertEqual(SharedWallEstimator.evaluate(a,b).reason,.notIndependent)
    }
    func testNonrectangularAndNonrigidNativeFaceDoNotPassThroughHeightBoxShortcut() throws {
        for nonrectangular in [true,false] {
            var original = structure()
            for i in original.rooms[1].surfaces.indices where original.rooms[1].surfaces[i].category == .wall {
                if nonrectangular { original.rooms[1].surfaces[i].polygonCorners = [.zero,.init(1,0,0),.init(1,1,0)] }
                else { original.rooms[1].surfaces[i].transform.columns.0 *= 2 }
            }
            XCTAssertTrue(try NativeWallFaceReview.review(originalSharedFrame:original).estimates.isEmpty)
        }
    }
    func testInvalidNativeInputFailsBeforeBuildingGeometry() {
        var original = structure();original.rooms[1].id = original.rooms[0].id
        XCTAssertThrowsError(try NativeWallFaceReview.review(originalSharedFrame:original))
        original = structure();original.rooms[0].surfaces[0].transform.columns.3.x = .nan
        XCTAssertThrowsError(try NativeWallFaceReview.review(originalSharedFrame:original))
    }
    func testPrivateNativeCorpusReportsCandidatesWithoutApplyingMeasurements() throws {
        guard let path = ProcessInfo.processInfo.environment["DWALK_NATIVE_HOUSE_REPLAY"] else {
            throw XCTSkip("Private native corpus absent; synthetic results are not native/field acceptance")
        }
        let root = URL(fileURLWithPath:path,isDirectory:true)
        let packages = try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
            .filter {$0.pathExtension == "housescan"}.sorted {$0.lastPathComponent < $1.lastPathComponent}
        XCTAssertFalse(packages.isEmpty)
        var report:[[String:Any]] = []
        for package in packages {
            let file = package.appendingPathComponent("structure.json"),before = try Data(contentsOf:file)
            let original = try RoomPackage.decoder.decode(StructureInput.self,from:before)
            let review = try NativeWallFaceReview.review(originalSharedFrame:original)
            XCTAssertEqual(try Data(contentsOf:file),before)
            XCTAssertTrue(review.house.allRooms.flatMap(\.walls).allSatisfy {$0.thicknessProvenance == nil})
            report.append(["id":original.id.uuidString,"sourceRooms":original.rooms.count,
                "derivedRooms":review.house.allRooms.count,"sourceWalls":review.sourceWallCount,
                "displayableWalls":NativeWallFaceReview.displayEstimates(review, for: review.house).count,
                "eligibleFaces":review.eligibleFaceCount,"pairs":review.evaluations.count,
                "reasons":Dictionary(grouping:review.evaluations,by:{$0.reason?.rawValue ?? "qualified"}).mapValues(\.count),
                "estimates":review.estimates.map { value -> [String:Any] in
                    ["roomIDs":value.roomIDs.map(\.uuidString),"wallIDs":value.wallIDs.map(\.uuidString),
                     "metres":value.thickness ?? 0,"spread":value.spread ?? 0]
                }])
        }
        if let output = ProcessInfo.processInfo.environment["DWALK_NATIVE_FACE_REPORT"] {
            try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys,.prettyPrinted])
                .write(to:URL(fileURLWithPath:output),options:.atomic)
        }
    }
}

extension NativeWallFaceReviewTests {
    func testRectangularPolygonsAndUnchangedUniqueMatchesOnly() throws {
        var original = structure()
        for i in original.rooms[1].surfaces.indices where original.rooms[1].surfaces[i].category == .wall {
            let size = original.rooms[1].surfaces[i].dimensions
            let x = size.x / 2, y = size.y / 2
            original.rooms[1].surfaces[i].polygonCorners = [.init(x,y,0),.init(x,-y,0),.init(-x,-y,0),.init(-x,y,0),.init(x,y,0)]
        }
        var review = try NativeWallFaceReview.review(originalSharedFrame: original)
        let estimates = NativeWallFaceReview.displayEstimates(review, for: review.house)
        XCTAssertEqual(estimates.count, 2)
        for value in estimates.values { XCTAssertEqual(value, 0.24, accuracy: 1e-5) }
        var edited = review.house
        edited.stories[0].rooms[0].walls[0].height += 0.1
        XCTAssertTrue(NativeWallFaceReview.displayEstimates(review, for: edited).isEmpty)
        review.evaluations += review.evaluations
        XCTAssertTrue(NativeWallFaceReview.displayEstimates(review, for: review.house).isEmpty)
    }
}
