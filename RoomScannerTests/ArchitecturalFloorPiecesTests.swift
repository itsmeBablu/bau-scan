import XCTest
@testable import RoomScanner

final class ArchitecturalFloorPiecesTests:XCTestCase {
    func testConcaveStairVoidUsesTheSameAreaInMeasurementsAndMeshPieces() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let center = room.transform.apply(room.floorBounds.center)
        let local:[Point2D] = [.init(x:-0.5,y:-0.5),.init(x:0.5,y:-0.5),.init(x:0.5,y:0),.zero,.init(x:0,y:0.5),.init(x:-0.5,y:0.5)]
        let feature = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:local.map { $0+center },sourceElementIDs:[])
        let house = House(room:room)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[],architecturalFeatures:[feature])
        let meshArea = ArchitecturalFloorPieces.pieces(house:house,features:[feature]).reduce(0) { $0+Polygon2D.area($1.polygon) }
        XCTAssertEqual(floor.areas.confirmedStairVoidArea,0.75,accuracy:1e-6)
        XCTAssertEqual(floor.areas.netFloorArea,meshArea,accuracy:1e-6)
        XCTAssertEqual(ArchitecturalFloorArea.net(room:room,features:[feature]),meshArea,accuracy:1e-6)
        XCTAssertEqual(ArchitecturalFloorArea.net(house:house,features:[feature]),meshArea,accuracy:1e-6)
        XCTAssertEqual(house.allRooms[0],room)
    }
    func testLevelLandingReplacesFloorPiecesInsteadOfDuplicatingArea() {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let center = room.transform.apply(room.floorBounds.center)
        let footprint:[Point2D] = [.init(x:center.x-0.5,y:center.y-0.5),.init(x:center.x+0.5,y:center.y-0.5),.init(x:center.x+0.5,y:center.y+0.5),.init(x:center.x-0.5,y:center.y+0.5)]
        let landing = ArchitecturalFeature(id:UUID(),kind:.landing,source:.manuallyConfirmed,footprint:footprint,bottomAboveFloor:0,topAboveFloor:0,sourceElementIDs:[])
        var duplicate = landing;duplicate.id = UUID()
        let house = House(room:room),features = [landing,duplicate]
        let labelled = ArchitecturalFloorPieces.labelledPieces(house:house,features:features)
        XCTAssertEqual(labelled.reduce(0) { $0+Polygon2D.area($1.polygon) },Polygon2D.area(room.floorPolygon),accuracy:1e-6)
        XCTAssertEqual(labelled.filter { $0.landingID != nil }.reduce(0) { $0+Polygon2D.area($1.polygon) },1,accuracy:1e-6)
        XCTAssertEqual(Set(labelled.compactMap(\.landingID)).count,1)
        XCTAssertEqual(labelled,ArchitecturalFloorPieces.labelledPieces(house:house,features:Array(features.reversed())))
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:house,sources:[],architecturalFeatures:[landing])
        let mesh = ProjectArchitecturalMesh.build(floor)
        XCTAssertTrue(mesh.groups.contains { $0.name.hasSuffix("/landing_"+landing.id.uuidString) })
        var area = 0.0
        for group in mesh.groups where group.name.hasSuffix("/floor_slab") || group.name.hasSuffix("/landing_"+landing.id.uuidString) {
            for triangle in mesh.triangles[group.triangles] {
                let a = mesh.positions[Int(triangle.x)],b = mesh.positions[Int(triangle.y)],c = mesh.positions[Int(triangle.z)]
                if a.y == 0,b.y == 0,c.y == 0 { area += Double(abs((b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x)))/2 }
            }
        }
        XCTAssertEqual(area,Polygon2D.area(room.floorPolygon),accuracy:0.0001)
        XCTAssertEqual(floor.house.allRooms[0],room)
    }
    func testConfirmedVoidIsRemovedFromModelCapsAndNetAreaWithoutChangingRoom() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let b = room.floorBounds,x = (b.minX+b.maxX)/2,y = (b.minY+b.maxY)/2
        let feature = ArchitecturalFeature(id:UUID(),kind:.stairOpening,source:.manuallyConfirmed,footprint:[.init(x:x-0.25,y:y-0.25),.init(x:x+0.25,y:y-0.25),.init(x:x+0.25,y:y+0.25),.init(x:x-0.25,y:y+0.25)],sourceElementIDs:[])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Ground",order:0,elevation:0,house:House(room:room),sources:[],architecturalFeatures:[feature])
        let pieces = ArchitecturalFloorPieces.pieces(house:floor.house,features:[feature])
        XCTAssertEqual(pieces.reduce(0) { $0+Polygon2D.area($1.polygon) },Polygon2D.area(room.floorPolygon)-0.25,accuracy:1e-6)
        let mesh = ProjectArchitecturalMesh.build(floor)
        var topArea = 0.0
        for group in mesh.groups where group.name.hasSuffix("/floor_slab") {
            for triangle in mesh.triangles[group.triangles] {
                let a = mesh.positions[Int(triangle.x)],b = mesh.positions[Int(triangle.y)],c = mesh.positions[Int(triangle.z)]
                if a.y == 0,b.y == 0,c.y == 0 { topArea += Double(abs((b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x)))/2 }
            }
        }
        XCTAssertEqual(topArea,floor.areas.netFloorArea,accuracy:0.0001)
        XCTAssertEqual(ArchitecturalFloorArea.net(room:room,features:[feature]),floor.areas.netFloorArea,accuracy:1e-6)
        XCTAssertEqual(ArchitecturalFloorArea.net(house:floor.house,features:[feature]),floor.areas.netFloorArea,accuracy:1e-6)
        XCTAssertEqual(ArchitecturalFloorArea.net(room:room,features:[]),Polygon2D.area(room.floorPolygon))
        XCTAssertEqual(floor.house.allRooms[0],room)
        var inferred = feature;inferred.source = .inferred
        XCTAssertEqual(ArchitecturalFloorPieces.pieces(house:floor.house,features:[inferred]).reduce(0) { $0+Polygon2D.area($1.polygon) },Polygon2D.area(room.floorPolygon),accuracy:1e-6)
    }
}
