import XCTest
@testable import RoomScanner

final class HouseBuilderTests: XCTestCase {
    func testDuplicateRoomIDReturnsTypedError() {
        let room = SyntheticRooms.rectangularRoom().scan
        XCTAssertThrowsError(try HouseBuilder().build(from:.init(rooms:[room,room]),name:"Invalid")) {
            XCTAssertEqual($0 as? HouseBuilder.BuildError,.duplicateRoomID(room.id))
        }
    }
    func testMultiStoryPDFHasOnePagePerStoryAndPNGStacksPages() throws {
        let house = try HouseBuilder().build(from: SyntheticRooms.twoStoryHouse(), name: "Maison")
        XCTAssertEqual(house.stories.count, 2)
        let pages = PlanRenderer.pages(of: house)
        XCTAssertEqual(pages.count, 2)
        XCTAssertEqual(pages[0].name, "Maison — " + StoryNaming.localizedName(for: house.stories[0].index))
        XCTAssertEqual(pages.map { $0.stories.count }, [1, 1])
        let pdf = PlanRenderer().pdfData(house)
        let text = String(decoding: pdf, as: UTF8.self)
        XCTAssertEqual(text.components(separatedBy: "/Type /Page\n").count - 1 + text.components(separatedBy: "/Type /Page ").count - 1, 2, "deux pages")
        let single = try HouseBuilder().build(from: SyntheticRooms.twoRoomApartment(), name: "Appartement")
        XCTAssertEqual(PlanRenderer.pages(of: single).count, 1, "un niveau → une page, nom inchangé")
        XCTAssertEqual(PlanRenderer.pages(of: single)[0].name, "Appartement")
        let png = try XCTUnwrap(PlanRenderer().image(house, pageSize: CGSize(width: 842, height: 595), pixelScale: 1))
        XCTAssertEqual(png.width, 842); XCTAssertEqual(png.height, 595 * 2, "pages empilées")
        let one = try XCTUnwrap(PlanRenderer().image(single, pageSize: CGSize(width: 842, height: 595), pixelScale: 1))
        XCTAssertEqual(one.height, 595)
    }

    func testRoomTintsDistinguishRoomsOnlyInHouses() {
        var r = PlanRenderer()
        XCTAssertFalse(r.options.tintRooms)
        r.options.tintRooms = true
        XCTAssertEqual(r.floorColor(forRoomAt: 0, of: 1), r.options.floorColor, "pièce seule : couleur par défaut")
        XCTAssertEqual(r.floorColor(forRoomAt: 0, of: 2), PlanRenderer.roomTint(0))
        XCTAssertNotEqual(r.floorColor(forRoomAt: 0, of: 2), r.floorColor(forRoomAt: 1, of: 2))
        XCTAssertEqual(PlanRenderer.roomTint(PlanRenderer.roomPalette.count + 1), PlanRenderer.roomTint(1), "cycle")
        r.options.tintRooms = false
        XCTAssertEqual(r.floorColor(forRoomAt: 3, of: 5), r.options.floorColor)
    }

    func testStoryDetectorClustersByFloorHeight() {
        let a = UUID(), b = UUID(), c = UUID(), d = UUID()
        let stories = StoryDetector().stories(floorHeights: [a: 0, b: 0.02, c: 2.7, d: -2.6])
        XCTAssertEqual(stories[d], 0, "le plus bas est le niveau 0")
        XCTAssertEqual(stories[a], 1); XCTAssertEqual(stories[b], 1, "0.02 m d'écart → même niveau")
        XCTAssertEqual(stories[c], 2)
        XCTAssertEqual(StoryDetector().stories(floorHeights: [:]), [:])
        XCTAssertEqual(StoryDetector(tolerance: 3).stories(floorHeights: [a: 0, c: 2.7]), [a: 0, c: 0])
    }

    func testFloorHeightFallsBackToWallBottoms() {
        var scan = SyntheticRooms.rectangularRoom(origin: .zero, width: 4, depth: 3, floorY: 2.7)
        XCTAssertEqual(StoryDetector.floorHeight(of: scan), 2.7, accuracy: 1e-5)
        scan.surfaces.removeAll { $0.category == .floor }
        XCTAssertEqual(StoryDetector.floorHeight(of: scan), 2.7, accuracy: 1e-5, "bas des murs")
    }

    func testTwoRoomApartmentIsOneStoryInSharedFrame() throws {
        let house = try HouseBuilder().build(from: SyntheticRooms.twoRoomApartment(), name: "Appartement")
        XCTAssertEqual(house.stories.count, 1)
        XCTAssertEqual(house.allRooms.map(\.name), [RoomNaming.defaultBaseName(.livingRoom), RoomNaming.defaultBaseName(.kitchen)])
        XCTAssertTrue(house.allRooms.allSatisfy { $0.transform == .identity }, "repère monde partagé")
        let b = house.bounds
        XCTAssertEqual(b.minX, 0, accuracy: 0.01); XCTAssertEqual(b.maxX, 7, accuracy: 0.01)
        XCTAssertEqual(b.minY, 0, accuracy: 0.01); XCTAssertEqual(b.maxY, 3, accuracy: 0.01)
        let m = HouseMeasurements(house: house)
        XCTAssertEqual(m.roomCount, 2); XCTAssertEqual(m.storyCount, 1)
        XCTAssertEqual(m.floorArea, 12 + 9, accuracy: 0.05)
        // Party wall (x = 4) present in each room: two overlapping collinear walls.
        let shared = house.allRooms.flatMap(\.walls).filter { abs($0.start.x - 4) < 0.01 && abs($0.end.x - 4) < 0.01 }
        XCTAssertEqual(shared.count, 2)
    }

    func testTwoStoryHouseGroupsRoomsByLevel() throws {
        let house = try HouseBuilder().build(from: SyntheticRooms.twoStoryHouse(), name: "Maison")
        XCTAssertEqual(house.stories.map(\.index), [0, 1])
        XCTAssertEqual(house.stories[0].rooms.map(\.name), [RoomNaming.defaultBaseName(.livingRoom), RoomNaming.defaultBaseName(.kitchen)])
        XCTAssertEqual(house.stories[1].rooms.map(\.name), [RoomNaming.defaultBaseName(.bedroom)])
        XCTAssertEqual(house.stories[1].rooms[0].story, 1)
        XCTAssertEqual(HouseMeasurements(house: house).storyCount, 2)
        XCTAssertEqual(StoryNaming.localizationKey(for: 0), "story.ground")
        XCTAssertEqual(StoryNaming.localizationKey(for: 2), "story.upper %lld")
    }

    func testDuplicateLabelsAreNumbered() throws {
        let s = StructureInput(rooms: [
            SyntheticRooms.rectangularRoom(origin: .zero, width: 3, depth: 3, label: .bedroom),
            SyntheticRooms.rectangularRoom(origin: Point2D(x: 3, y: 0), width: 3, depth: 3, label: .bedroom),
        ])
        let bedroom = RoomNaming.defaultBaseName(.bedroom)
        XCTAssertEqual(try HouseBuilder().build(from: s, name: "M").allRooms.map(\.name), [bedroom, "\(bedroom) 2"])
    }

    func testHouseRendersAndExportsAcrossRooms() throws {
        let house = try HouseBuilder().build(from: SyntheticRooms.twoRoomApartment(), name: "Appartement")
        XCTAssertGreaterThan(PlanRenderer().pdfData(house).count, 1000)
        let svg = SVGExporter().svg(for: house)
        XCTAssertEqual(svg.components(separatedBy: "data-role=\"room-floor\"").count - 1, 2, "One floor per room; wall polygons are separate geometry")
        let mesh = PlanMeshBuilder().build(house)
        let names = [RoomNaming.defaultBaseName(.livingRoom), RoomNaming.defaultBaseName(.kitchen)]
        XCTAssertEqual(mesh.groups.map(\.name), names.flatMap { name in ["walls", "doors", "floor"].map { "\(name)/\($0)" } })
        let dxf = try DXFExporterTestsSupport.pairs(DXFExporter().dxf(for: house))
        XCTAssertEqual(dxf.filter { $0 == (0, "ARC") }.count, 2, "une porte par pièce")
    }

    func testOrthogonalSnapAngleAndRotatedDoorPlanRenderCleanly() throws {
        let base = try HouseBuilder().build(from: SyntheticRooms.twoRoomApartment(), name: "Floor")
        let rotated = RoomFeatureAlignment.rotatedPreview(base, radians: 0.5)
        let snap = RoomFeatureAlignment.orthogonalSnapAngle(rotated)
        let residual = snap + 0.5
        XCTAssertTrue(abs(sin(residual)) < 0.02 || abs(cos(residual)) < 0.02, "orthogonal snap should restore axis alignment")

        let aligned = RoomFeatureAlignment.rotatedPreview(rotated, radians: snap)
        var renderer = PlanRenderer()
        renderer.options.showNorthCompass = true
        renderer.options.northAngleRadians = snap
        XCTAssertGreaterThan(renderer.pdfData(aligned).count, 1000)
        let png = try XCTUnwrap(renderer.image(aligned, pageSize: CGSize(width: 842, height: 595), pixelScale: 1))
        XCTAssertEqual(png.width, 842)
        XCTAssertEqual(png.height, 595)
    }
}

enum DXFExporterTestsSupport {
    static func pairs(_ dxf: String) throws -> [(Int, String)] {
        let lines = dxf.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        var out: [(Int, String)] = []
        for i in stride(from: 0, to: lines.count - 1, by: 2) {
            guard let code = Int(lines[i].trimmingCharacters(in: .whitespaces)) else { throw NSError(domain: "dxf", code: 1) }
            out.append((code, String(lines[i + 1])))
        }
        return out
    }
}
