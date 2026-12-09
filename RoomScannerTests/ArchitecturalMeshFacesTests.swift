import XCTest
@testable import RoomScanner
final class ArchitecturalMeshFacesTests:XCTestCase {
    func testConnectedSlopeBoundaryAndFurnitureExclusion() throws {
        let patch = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:[.init(x:0,y:1,z:0),.init(x:2,y:1,z:0),.init(x:2,y:3,z:2),.init(x:0,y:3,z:2)],triangleIndices:[0,1,2,0,2,3],faceClasses:[3,3])
        let snapshot = TechnicalMeshSnapshot(timestamp:0,patches:[patch],alignmentVerified:true,truncated:false)
        let result = ArchitecturalMeshFaces.extract(snapshot)
        XCTAssertEqual(result.faces.count,1)
        let face = try XCTUnwrap(result.faces.first)
        XCTAssertEqual(face.kind,.slope);XCTAssertEqual(face.vertices.count,4)
        XCTAssertEqual(try XCTUnwrap(face.slopeFromHorizontal),45,accuracy:1e-8)
        XCTAssertEqual(result.faces,ArchitecturalMeshFaces.extract(snapshot).faces)
        var furniture = patch;furniture.faceClasses = [4,4]
        XCTAssertTrue(ArchitecturalMeshFaces.extract(.init(timestamp:0,patches:[furniture],alignmentVerified:true,truncated:false)).faces.isEmpty)
    }
}

extension ArchitecturalMeshFacesTests {
    func testOpeningInventoryKeepsRoofWindowEdgesAndExcludesFurniture() throws {
        let vertices:[TechnicalPoint3] = [.init(x:0,y:1,z:0),.init(x:2,y:1,z:0),.init(x:2,y:3,z:2),.init(x:0,y:3,z:2)]
        let window = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:vertices,triangleIndices:[0,1,2,0,2,3],faceClasses:[6,6])
        let table = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:vertices,triangleIndices:[0,1,2,0,2,3],faceClasses:[4,4])
        let seat = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:vertices,triangleIndices:[0,1,2,0,2,3],faceClasses:[5,5])
        let snapshot = TechnicalMeshSnapshot(timestamp:0,patches:[window,table,seat],alignmentVerified:true,truncated:false)
        XCTAssertTrue(ArchitecturalMeshFaces.extract(snapshot).faces.isEmpty)
        let inventory = ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true)
        XCTAssertEqual(inventory.faces.count,1)
        let face = try XCTUnwrap(inventory.faces.first)
        XCTAssertEqual(face.kind,.window)
        XCTAssertEqual(face.vertices.count,4)
        XCTAssertEqual(try XCTUnwrap(face.slopeFromHorizontal),45,accuracy:1e-8)
    }
}

extension ArchitecturalMeshFacesTests {
    func testAdjacentCoplanarAnchorsStitchWithoutFillingGaps() throws {
        func face(_ x:Double)->ArchitecturalEnvelope.Face {
            .init(id:UUID(),kind:.slope,vertices:[.init(x:x,y:1,z:0),.init(x:x+2,y:1,z:0),.init(x:x+2,y:3,z:2),.init(x:x,y:3,z:2)],inferred:false)
        }
        let a = face(0),b = face(2)
        let joined = ArchitecturalMeshFaces.stitch([a,b])
        XCTAssertEqual(joined.count,1)
        XCTAssertEqual(joined[0].area,a.area+b.area,accuracy:1e-8)
        XCTAssertEqual(Set(joined[0].sourceFaceIDs ?? []),Set([a.id,b.id]))
        XCTAssertEqual(joined,ArchitecturalMeshFaces.stitch([b,a]))
        XCTAssertEqual(ArchitecturalMeshFaces.stitch([a,face(2.02)]).count,2)
        XCTAssertEqual(ArchitecturalMeshFaces.stitch([a,face(1)]).count,2)
    }
}
