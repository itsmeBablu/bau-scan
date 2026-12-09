import XCTest
@testable import RoomScanner

final class ArchitecturalBoundaryIndexTests:XCTestCase {
    func testReversedSharedEdgesMatchAcrossCellBoundaryAndAmbiguityIsUnknown() {
        let a = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0.019,y:1,z:0),.init(x:2.019,y:1,z:0),.init(x:2,y:3,z:2)],inferred:false)
        let b = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:2.021,y:1,z:0),.init(x:0.021,y:1,z:0),.init(x:0,y:0,z:0)],inferred:false)
        let index = ArchitecturalBoundaryIndex([a,b])
        XCTAssertEqual(index.neighbour(faceID:a.id,start:a.vertices[0],end:a.vertices[1]),.wall)
        var third = b;third.id = UUID()
        XCTAssertNil(ArchitecturalBoundaryIndex([a,b,third]).neighbour(faceID:a.id,start:a.vertices[0],end:a.vertices[1]))
        XCTAssertNil(index.neighbour(faceID:a.id,start:.init(x:100,y:1,z:0),end:a.vertices[1]))
    }
}
