import XCTest
import CoreGraphics
@testable import RoomScanner

final class PlanRendererTests: XCTestCase {
    func testOpeningReviewHighlightsOnlySelectedJambsInTransformedRoom() throws {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Review")
        room.floorPolygon = [.zero,.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        room.transform = .init(translation:.init(x:7,y:-3),rotation:0.41)
        room.walls = [];room.objects = []
        let first = UUID(),second = UUID()
        room.openings = [first,second].enumerated().map { index,id in
            .init(id:id,kind:.opening,wallID:nil,center:.init(x:index == 0 ? 1 : 3,y:1),width:0.7,height:2,sillHeight:0,angle:0,confidence:.high)
        }
        let original = room,house = House(room:room),size = CGSize(width:800,height:600)
        var renderer = PlanRenderer();renderer.options.mode = .fill
        renderer.options.showDimensions = false;renderer.options.showOpeningDimensions = false
        renderer.options.showObjects = false;renderer.options.showRoomLabels = false
        func orangeX(_ image:CGImage) throws -> [Int] {
            let (data,stride) = try XCTUnwrap(pixels(image))
            return (0..<image.height).flatMap { y in (0..<image.width).filter { x in
                let i = y*stride+x*4
                return data[i]>230 && data[i+1]>80 && data[i+1]<160 && data[i+2]<40
            } }
        }
        XCTAssertTrue(try orangeX(XCTUnwrap(renderer.image(house,pixels:size))).isEmpty)
        renderer.options.highlightedOpeningIDs = [first]
        let a = try orangeX(XCTUnwrap(renderer.image(house,pixels:size)))
        XCTAssertGreaterThan(a.count,20)
        renderer.options.highlightedOpeningIDs = [second]
        let b = try orangeX(XCTUnwrap(renderer.image(house,pixels:size)))
        XCTAssertGreaterThan(b.count,20)
        XCTAssertLessThan(Double(a.reduce(0,+))/Double(max(1,a.count))+50,Double(b.reduce(0,+))/Double(max(1,b.count)))
        renderer.options.highlightedOpeningIDs = [UUID()]
        XCTAssertTrue(try orangeX(XCTUnwrap(renderer.image(house,pixels:size))).isEmpty)
        XCTAssertEqual(room,original)
    }

    func testMeasuredTextOccupancyUsesDrawnGlyphRotationAndBaseline() throws {
        let context = try XCTUnwrap(CGContext(data:nil,width:400,height:400,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
        let renderer = PlanRenderer(),center = CGPoint(x:200,y:200)
        let horizontal = renderer.drawText("1234 mm",at:center,angle:0,fontSize:12,color:CGColor(gray:0,alpha:1),measureBounds:true,in:context)
        let vertical = renderer.drawText("1234 mm",at:center,angle:.pi/2,fontSize:12,color:CGColor(gray:0,alpha:1),measureBounds:true,in:context)
        XCTAssertGreaterThan(horizontal.width,horizontal.height)
        XCTAssertEqual(horizontal.width,vertical.height,accuracy:0.0001)
        XCTAssertEqual(horizontal.height,vertical.width,accuracy:0.0001)
        XCTAssertEqual(vertical.minX,center.x-(horizontal.maxY-center.y),accuracy:0.0001)
        XCTAssertEqual(vertical.minY,center.y+(horizontal.minX-center.x),accuracy:0.0001)
    }
    func testConfirmedStairVoidIsNotPaintedAsFloor() throws {
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        room.walls = [];room.openings = [];room.objects = [];room.transform = .identity
        room.floorPolygon = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:3),.init(x:0,y:3)]
        let before = room,house = House(room:room)
        let void = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:[.init(x:1,y:1),.init(x:2,y:1),.init(x:2,y:2),.init(x:1,y:2)],sourceElementIDs:[])
        var renderer = PlanRenderer();renderer.options.mode = .fill
        renderer.options.showRoomLabels = false;renderer.options.showObjects = false;renderer.options.showDimensions = false
        renderer.options.floorColor = CGColor(gray:0,alpha:1)
        func floorPixels(_ image:CGImage) throws -> Int {
            let (bytes,stride) = try XCTUnwrap(pixels(image))
            return (0..<image.height).reduce(0) { count,y in
                count+(0..<image.width).filter { x in let i = y*stride+x*4;return Int(bytes[i])+Int(bytes[i+1])+Int(bytes[i+2]) < 90 }.count
            }
        }
        let plain = try floorPixels(XCTUnwrap(renderer.image(house,pixels:CGSize(width:800,height:600))))
        renderer.options.architecturalFeatures = [void]
        let cut = try floorPixels(XCTUnwrap(renderer.image(house,pixels:CGSize(width:800,height:600))))
        XCTAssertEqual(Double(plain-cut)/Double(plain),1.0/12,accuracy:0.01)
        XCTAssertEqual(room,before)
    }
    func testDetailedFurnitureSymbolsStayInsideMeasuredRotatedFootprints() throws {
        let plan = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        var object = try XCTUnwrap(plan.objects.first)
        object.angle = 0.73
        for category in ["bed","sink","bathtub","toilet","stove","washer","television"] {
            object.category = category
            let original = object, symbol = PlanFurnitureSymbol(object)
            XCTAssertFalse(symbol.detail.isEmpty,category)
            let inverse = Transform2D(translation:.zero,rotation:-object.angle)
            for segment in symbol.detail {
                for point in [segment.start,segment.end] {
                    let local = inverse.apply(point-object.center)
                    XCTAssertLessThanOrEqual(abs(local.x),object.size.width/2+0.000001,category)
                    XCTAssertLessThanOrEqual(abs(local.y),object.size.depth/2+0.000001,category)
                }
            }
            XCTAssertEqual(object,original)
        }
    }

    func testInteriorAndExteriorHatchesHaveIndependentRendering() throws {
        let house = try HouseBuilder().build(from:SyntheticRooms.twoRoomApartment(),name:"Zones")
        let before = house
        let graph = HouseWallGraph(house:house)
        XCTAssertTrue(graph.walls.contains { $0.wallType == .interior })
        var renderer = PlanRenderer()
        let plain = try XCTUnwrap(renderer.pngData(house,pixels:CGSize(width:700,height:500)))
        renderer.options.interiorWallHatch = .cross
        let inner = try XCTUnwrap(renderer.pngData(house,pixels:CGSize(width:700,height:500)))
        renderer.options.exteriorWallHatch = .brick
        let both = try XCTUnwrap(renderer.pngData(house,pixels:CGSize(width:700,height:500)))
        XCTAssertNotEqual(plain,inner); XCTAssertNotEqual(inner,both)
        XCTAssertEqual(house,before)
    }

    func testHatchScaleAngleAndInvalidPreferencesRenderSafely() throws {
        let plan = house()
        var renderer = PlanRenderer(); renderer.options.wallHatch = .brick
        for (scale,angle) in [(0.5,0.0),(4.0,180.0),(1.0,45.0),(Double.nan,Double.infinity)] {
            renderer.options.hatchScale = scale; renderer.options.hatchAngle = angle
            XCTAssertNotNil(renderer.image(plan,pageSize:CGSize(width:500,height:400),pixelScale:1))
        }
    }

    func testWallHatchModesRenderWithoutChangingSourceHouse() throws {
        let original = house(),before = original
        var renderer = PlanRenderer()
        renderer.options.showObjects = false; renderer.options.showDimensions = false
        renderer.options.showOpeningDimensions = false; renderer.options.showRoomLabels = false
        let solid = try XCTUnwrap(renderer.image(original,pageSize:CGSize(width:600,height:400),pixelScale:1))
        let solidInk = darkPixelRatio(solid)
        for mode in PlanRenderer.WallHatch.allCases.filter({ $0 != .solid }) {
            renderer.options.wallHatch = mode
            let image = try XCTUnwrap(renderer.image(original,pageSize:CGSize(width:600,height:400),pixelScale:1))
            XCTAssertGreaterThan(darkPixelRatio(image),0)
            XCTAssertLessThan(darkPixelRatio(image),solidInk)
            XCTAssertEqual(original,before)
        }
    }

    func testLaterFloorCannotCoverEarlierRoomNameAndArea() throws {
        var first = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        first.walls = []; first.openings = []; first.objects = []
        first.floorPolygon = [.init(x:0,y:0),.init(x:4,y:0),.init(x:4,y:2),.init(x:0,y:2)]
        var later = first; later.id = UUID(); later.name = "Other"
        later.floorPolygon = [.init(x:0,y:0),.init(x:10,y:0),.init(x:10,y:10),.init(x:0,y:10)]
        // Deliberate overlap isolates paint order, not physical-room inference.
        let house = House(name:"Label regression",stories:[.init(index:0,rooms:[first,later])])
        var renderer = PlanRenderer()
        renderer.options.mode = .fill; renderer.options.showDimensions = false
        renderer.options.showOpeningDimensions = false; renderer.options.showObjects = false
        let labelled = try XCTUnwrap(renderer.image(house,pageSize:CGSize(width:600,height:600),pixelScale:1))
        renderer.options.showRoomLabels = false
        let plain = try XCTUnwrap(renderer.image(house,pageSize:CGSize(width:600,height:600),pixelScale:1))
        // Left strip includes the first label; the second label is near x=300.
        let region = CGRect(x:0,y:0,width:240,height:600)
        XCTAssertGreaterThan(darkPixelRatio(try XCTUnwrap(labelled.cropping(to:region))),
                             darkPixelRatio(try XCTUnwrap(plain.cropping(to:region)))+0.0001)
    }

    func testSharedCapturedOpeningHasOneSymbolWithoutDeletingRoomCutouts() throws {
        var a = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"A")
        var opening = try XCTUnwrap(a.openings.first); opening.kind = .opening
        a.openings = [opening]
        var b = a; b.id = UUID()
        let before = [a,b]
        XCTAssertEqual(PlanRenderer.duplicateOpeningIndices(in:before)[b.id],[0])
        XCTAssertEqual([a,b],before)
        b.story = 1
        XCTAssertTrue(PlanRenderer.duplicateOpeningIndices(in:[a,b]).isEmpty)
        b.story = 0; b.transform.translation.x = 5
        XCTAssertTrue(PlanRenderer.duplicateOpeningIndices(in:[a,b]).isEmpty)
    }

    func testSharedDoorHasOneSwingWithoutChangingOtherStoriesOrDistinctDoors() throws {
        var a = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "A")
        let door = try XCTUnwrap(a.openings.first { $0.kind == .door })
        a.openings = [door]
        var b = a; b.id = UUID()
        b.openings[0].id = UUID()
        b.openings[0].angle += .pi
        let hidden = PlanRenderer.duplicateDoorIndices(in: [a, b])
        XCTAssertNil(hidden[a.id])
        XCTAssertEqual(hidden[b.id], [0])
        let house = House(name: "Shared doorway", stories: [Story(index: 0, rooms: [a, b])])
        let pairs = try DXFExporterTestsSupport.pairs(DXFExporter().dxf(for: house))
        XCTAssertEqual(pairs.filter { $0 == (0, "ARC") }.count, 1)
        b.story = 1
        XCTAssertTrue(PlanRenderer.duplicateDoorIndices(in: [a, b]).isEmpty)
        b.story = 0
        b.transform.translation.x = 4
        XCTAssertTrue(PlanRenderer.duplicateDoorIndices(in: [a, b]).isEmpty)
        b.transform.translation = .zero
        b.openings[0].angle = door.angle + .pi / 2
        XCTAssertTrue(PlanRenderer.duplicateDoorIndices(in: [a, b]).isEmpty)
    }
    private func house() -> House {
        House(room: FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon"))
    }

    func testStandardScaleFitsA4Landscape() {
        // Room plus length/thickness lanes is 5.7 x 4.7 m. At 1:25
        // it needs 646 x 533 pt, so a 500 pt height must select 1:50.
        let b = Rect2D(minX: -2, minY: -1.5, maxX: 2, maxY: 1.5)
        XCTAssertEqual(PlanRenderer.standardScale(fitting: b, into: CGSize(width: 750, height: 500)), 50)
        XCTAssertEqual(PlanRenderer.standardScale(fitting: b, into: CGSize(width: 750, height: 550)), 25)
        XCTAssertEqual(PlanRenderer.standardScale(fitting: b, into: CGSize(width: 750, height: 400)), 50, "trop bas pour 1:25 → 1:50")
        // Large house 30 x 20 m (31.7 x 21.7 m): 1:100 needs 899 x 615 pt.
        XCTAssertEqual(PlanRenderer.standardScale(fitting: Rect2D(minX: 0, minY: 0, maxX: 30, maxY: 20), into: CGSize(width: 900, height: 620)), 100)
        XCTAssertEqual(PlanRenderer.standardScale(fitting: Rect2D(minX: 0, minY: 0, maxX: 30, maxY: 20), into: CGSize(width: 750, height: 400)), 200)
        // Minuscule zone → l'échelle la plus petite disponible
        XCTAssertEqual(PlanRenderer.standardScale(fitting: b, into: CGSize(width: 10, height: 10)), 500)
    }

    func testPNGHasExpectedSizeAndInk() throws {
        let png = try XCTUnwrap(PlanRenderer().pngData(house(), pixels: CGSize(width: 800, height: 600)))
        let src = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData, nil))
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
        XCTAssertEqual(img.width, 800); XCTAssertEqual(img.height, 600)
        XCTAssertGreaterThan(darkPixelRatio(img), 0.003, "les murs doivent laisser de l'encre")
        XCTAssertLessThan(darkPixelRatio(img), 0.5, "mais la page reste majoritairement blanche")
    }

    func testPDFIsValidAndVectorial() throws {
        let pdf = PlanRenderer().pdfData(house(), title: "Salon")
        XCTAssertTrue(String(decoding: pdf.prefix(5), as: UTF8.self).hasPrefix("%PDF-"))
        let doc = try XCTUnwrap(CGPDFDocument(CGDataProvider(data: pdf as CFData)!))
        XCTAssertEqual(doc.numberOfPages, 1)
        let box = doc.page(at: 1)!.getBoxRect(.mediaBox)
        XCTAssertEqual(box.width, 842, accuracy: 0.5); XCTAssertEqual(box.height, 595, accuracy: 0.5)
        XCTAssertGreaterThan(pdf.count, 2000)
    }

    func testFillModeWithoutTitleBlockUsesMoreOfTheCanvas() throws {
        var page = PlanRenderer(); page.options.mode = .page(titleBlock: false)
        var fill = PlanRenderer(); fill.options.mode = .fill
        let size = CGSize(width: 600, height: 400)
        let a = try XCTUnwrap(page.image(house(), pixels: size)), b = try XCTUnwrap(fill.image(house(), pixels: size))
        XCTAssertGreaterThan(inkBounds(b).width, inkBounds(a).width, "en mode remplissage le plan occupe plus de largeur")
    }

    func testPagePNGKeepsPointScale() throws {
        let png = try XCTUnwrap(PlanRenderer().pngData(house(), pageSize: CGSize(width: 842, height: 595), pixelScale: 3))
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(png as CFData, nil)!, 0, nil))
        XCTAssertEqual(img.width, 2526); XCTAssertEqual(img.height, 1785)
    }

    func testInteriorSideOnLShape() {
        let plan = FloorPlanBuilder().build(from: SyntheticRooms.lShapedRoom(), name: "L")
        let side = PlanRenderer.InteriorSide(polygon: plan.floorPolygon, fallback: plan.bounds.center)
        // Reentrant wall (3,3)->(3,5): interior on left (x < 3), bounding box centroid on right.
        let inner = plan.walls.first { abs($0.start.x - 3) < 0.01 && abs($0.end.x - 3) < 0.01 }!
        let inward = side.inward(of: inner.segment)
        XCTAssertTrue(Polygon2D.contains(plan.floorPolygon, inner.segment.midpoint + inward * 0.05))
        XCTAssertLessThan(inward.x, 0)
    }

    func testPointInPolygon() {
        let sq = [Point2D(x: 0, y: 0), Point2D(x: 4, y: 0), Point2D(x: 4, y: 3), Point2D(x: 0, y: 3)]
        XCTAssertTrue(Polygon2D.contains(sq, Point2D(x: 1, y: 1)))
        XCTAssertFalse(Polygon2D.contains(sq, Point2D(x: 5, y: 1)))
        XCTAssertFalse(Polygon2D.contains(SyntheticRooms.lShapeCorners, Point2D(x: 5, y: 4)), "l'encoche du L est dehors")
    }

    func testThumbnail() throws {
        let plan = FloorPlanBuilder().build(from: SyntheticRooms.lShapedRoom(), name: "Chambre")
        let png = try XCTUnwrap(PlanRenderer.thumbnailPNG(for: plan))
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(png as CFData, nil)!, 0, nil))
        XCTAssertEqual(img.width, 600); XCTAssertEqual(img.height, 400)
    }

    func testWallPiecesAreCutAroundOpenings() {
        let plan = FloorPlanBuilder().build(from: SyntheticRooms.rectangularRoom().scan, name: "Salon")
        let renderer = PlanRenderer()
        let door = plan.openings.first { $0.kind == .door }!
        let south = plan.wall(withID: door.wallID)!
        let pieces = renderer.wallPieces(south, openings: [door])
        XCTAssertEqual(pieces.count, 2)
        XCTAssertEqual(pieces.reduce(0) { $0 + $1.length }, south.length - door.width, accuracy: 0.001)
        XCTAssertEqual(renderer.wallPieces(south, openings: []).count, 1)
    }

    func testEmptyHouseStillRenders() throws {
        let empty = House(room: FloorPlanBuilder().build(from: ScanInput(surfaces: []), name: "Vide"))
        XCTAssertNotNil(PlanRenderer().pngData(empty, pixels: CGSize(width: 200, height: 100)))
        XCTAssertTrue(String(decoding: PlanRenderer().pdfData(empty).prefix(4), as: UTF8.self) == "%PDF")
    }

    /// Writes renderings to `<tmp>/RoomScannerPlanSamples` for visual inspection.
    func testWriteSamplesForInspection() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("RoomScannerPlanSamples", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var fr = PlanRenderer(); fr.options.locale = Locale(identifier: "fr_FR")
        try fr.pdfData(house(), title: "Salon").write(to: dir.appendingPathComponent("salon.pdf"))
        try XCTUnwrap(fr.pngData(house(), pageSize: CGSize(width: 842, height: 595), pixelScale: 2)).write(to: dir.appendingPathComponent("salon.png"))
        let l = House(room: FloorPlanBuilder().build(from: SyntheticRooms.lShapedRoom(), name: "Chambre"))
        try XCTUnwrap(fr.pngData(l, pageSize: CGSize(width: 842, height: 595), pixelScale: 2)).write(to: dir.appendingPathComponent("chambre-L.png"))
        try XCTUnwrap(PlanRenderer.thumbnailPNG(for: house().allRooms[0])).write(to: dir.appendingPathComponent("thumb.png"))
    }

    // MARK: helpers

    private func pixels(_ img: CGImage) -> (data: [UInt8], bpr: Int)? {
        guard let ctx = CGContext(data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
        return (Array(UnsafeBufferPointer(start: ptr, count: ctx.bytesPerRow * img.height)), ctx.bytesPerRow)
    }

    private func darkPixelRatio(_ img: CGImage) -> Double {
        guard let (d, bpr) = pixels(img) else { return 0 }
        var dark = 0
        for y in 0..<img.height { for x in 0..<img.width {
            let i = y * bpr + x * 4
            if Int(d[i]) + Int(d[i + 1]) + Int(d[i + 2]) < 3 * 110 { dark += 1 }
        } }
        return Double(dark) / Double(img.width * img.height)
    }

    private func inkBounds(_ img: CGImage) -> CGRect {
        guard let (d, bpr) = pixels(img) else { return .zero }
        var minX = img.width, maxX = 0, minY = img.height, maxY = 0
        for y in 0..<img.height { for x in 0..<img.width {
            let i = y * bpr + x * 4
            if Int(d[i]) + Int(d[i + 1]) + Int(d[i + 2]) < 3 * 110 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
        } }
        return maxX < minX ? .zero : CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
