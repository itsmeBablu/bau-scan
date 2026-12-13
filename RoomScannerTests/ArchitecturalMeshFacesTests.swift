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
        XCTAssertTrue(ArchitecturalMeshFaces.extract(roofWithOpening(openingSide:0.04),includeOpenings:true).faces.isEmpty,"A filtered tiny opening must not silently fill its roof hole")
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

extension ArchitecturalMeshFacesTests {
    private func roofWithOpening(_ classification:UInt8 = 6,inset:Double = 0,openingSide:Double = 2) -> TechnicalMeshSnapshot {
        let low = 2-openingSide/2,high = 2+openingSide/2
        let flat:[(Double,Double)] = [(0,0),(4,0),(4,4),(0,4),(low,low),(high,low),(high,high),(low,high)]
        var vertices = flat.map { TechnicalPoint3(x:$0.0,y:1+0.5*$0.1,z:$0.1) }
        var indices:[UInt32] = [0,1,5,0,5,4,1,2,6,1,6,5,2,3,7,2,7,6,3,0,4,3,4,7]
        if inset == 0 { indices += [4,5,6,4,6,7] }
        else {
            vertices.append(.init(x:2,y:2+inset,z:2))
            indices += [4,5,8,5,6,8,6,7,8,7,4,8]
        }
        let count = inset == 0 ? 2 : 4
        return .init(timestamp:0,patches:[.init(anchorID:UUID(),vertices:vertices,triangleIndices:indices,faceClasses:Array(repeating:3,count:8)+Array(repeating:classification,count:count))],alignmentVerified:true,truncated:false)
    }
    func testObservedCoplanarWindowBacksRoofHostWithoutFillingUnknownHoles() throws {
        let snapshot = roofWithOpening()
        let result = ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true)
        let roof = try XCTUnwrap(result.faces.first {$0.kind == .slope}),window = try XCTUnwrap(result.faces.first {$0.kind == .window})
        XCTAssertEqual(result.rejectedComponents,0)
        XCTAssertEqual(roof.area,16*sqrt(1.25),accuracy:1e-8)
        XCTAssertTrue(roof.sourceFaceIDs?.contains(window.id) == true)
        let proposals = InclinedOpening.proposals(observations:[window],envelope:.init(faces:[roof]))
        var opening = try XCTUnwrap(proposals.first);opening.confirmed = true
        let pieces = try EnvelopeOpeningCuts.polygons(face:roof,openings:[opening])
        let area = pieces.reduce(0.0) {$0+ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:$1,inferred:false).area}
        XCTAssertEqual(area,12*sqrt(1.25),accuracy:1e-8)
        XCTAssertEqual(result.faces,ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true).faces)
        XCTAssertTrue(ArchitecturalMeshFaces.extract(roofWithOpening(4),includeOpenings:true).faces.isEmpty,"Furniture must not close a roof hole")
        XCTAssertFalse(ArchitecturalMeshFaces.extract(roofWithOpening(6,inset:0.2),includeOpenings:true).faces.contains {$0.kind == .slope},"An inset or incomplete pane is not a coplanar roof backing")
        XCTAssertTrue(ArchitecturalMeshFaces.extract(snapshot).faces.isEmpty)
    }
    func testObservedDoorNotchGetsAHostWithoutLosingItsDoorBoundary() throws {
        let p:[TechnicalPoint3] = [.init(x:0,y:0,z:0),.init(x:1,y:0,z:0),.init(x:2,y:0,z:0),.init(x:3,y:0,z:0),.init(x:3,y:3,z:0),.init(x:0,y:3,z:0),.init(x:1,y:2,z:0),.init(x:2,y:2,z:0)]
        let indices:[UInt32] = [0,1,6,0,6,5,2,3,4,2,4,7,6,7,4,6,4,5,1,2,7,1,7,6]
        let snapshot = TechnicalMeshSnapshot(timestamp:0,patches:[.init(anchorID:UUID(),vertices:p,triangleIndices:indices,faceClasses:[1,1,1,1,1,1,7,7])],alignmentVerified:true,truncated:false)
        let result = ArchitecturalMeshFaces.extract(snapshot,includeOpenings:true)
        let host = try XCTUnwrap(result.faces.first {$0.kind == .wall}),door = try XCTUnwrap(result.faces.first {$0.kind == .door})
        XCTAssertEqual(host.area,9,accuracy:1e-8)
        let proposals = InclinedOpening.proposals(observations:[door],envelope:.init(faces:[host]),includeVerticalHosts:true)
        XCTAssertTrue(try XCTUnwrap(proposals.first).isDoor)
        XCTAssertEqual(door.area,2,accuracy:1e-8)
    }
}

extension ArchitecturalMeshFacesTests {
    func testExactRepeatedTriangleVerticesFormOneObservedRoofFace() throws {
        let a = TechnicalPoint3(x:0,y:1,z:0),b = TechnicalPoint3(x:0.3,y:1,z:0)
        let c = TechnicalPoint3(x:0.3,y:1.3,z:0.3),d = TechnicalPoint3(x:0,y:1.3,z:0.3)
        let patch = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:[a,b,c,a,c,d],triangleIndices:[0,1,2,3,4,5],faceClasses:[3,3])
        let snapshot = TechnicalMeshSnapshot(timestamp:0,patches:[patch],alignmentVerified:true,truncated:false)
        let result = ArchitecturalMeshFaces.extract(snapshot)
        let face = try XCTUnwrap(result.faces.first)
        XCTAssertEqual(result.faces.count,1);XCTAssertEqual(result.rejectedComponents,0)
        XCTAssertEqual(face.area,0.09*sqrt(2),accuracy:1e-10)
        XCTAssertEqual(Set(face.vertices.map { "\($0.x),\($0.y),\($0.z)" }),Set([a,b,c,d].map { "\($0.x),\($0.y),\($0.z)" }))
        XCTAssertFalse(face.inferred);XCTAssertNil(face.originalVertices)
        XCTAssertEqual(result.faces,ArchitecturalMeshFaces.extract(snapshot).faces)
        var incomplete = patch;incomplete.faceClasses = [3,4]
        XCTAssertTrue(ArchitecturalMeshFaces.extract(.init(timestamp:0,patches:[incomplete],alignmentVerified:true,truncated:false)).faces.isEmpty,"Furniture cannot supply the missing observed roof triangle")
    }

    func testSmallAdjacentObservedPatchesJoinBeforeAreaFiltering() throws {
        func patch(_ x:Double) -> TechnicalMeshSnapshot.Patch {
            .init(anchorID:UUID(),vertices:[.init(x:x,y:1,z:0),.init(x:x+0.2,y:1,z:0),.init(x:x+0.2,y:1.3,z:0.3),.init(x:x,y:1.3,z:0.3)],triangleIndices:[0,1,2,0,2,3],faceClasses:[3,3])
        }
        let a = patch(0),b = patch(0.2)
        let snapshot = TechnicalMeshSnapshot(timestamp:0,patches:[a,b],alignmentVerified:true,truncated:false)
        let result = ArchitecturalMeshFaces.extract(snapshot)
        let face = try XCTUnwrap(result.faces.first)
        XCTAssertEqual(result.faces.count,1);XCTAssertEqual(result.rejectedComponents,0)
        XCTAssertEqual(face.area,0.12*sqrt(2),accuracy:1e-10)
        XCTAssertEqual(face.sourceFaceIDs?.count,2)
        XCTAssertFalse(face.inferred);XCTAssertNil(face.originalVertices)
        XCTAssertEqual(result.faces,ArchitecturalMeshFaces.extract(.init(timestamp:0,patches:[b,a],alignmentVerified:true,truncated:false)).faces)
        let separated = ArchitecturalMeshFaces.extract(.init(timestamp:0,patches:[a,patch(0.22)],alignmentVerified:true,truncated:false))
        XCTAssertTrue(separated.faces.isEmpty)
        XCTAssertEqual(separated.rejectedComponents,2)
    }

    func testCoincidentDuplicateTrianglesAndNonfinitePatchesAreNotEnvelopes() {
        let a = TechnicalPoint3(x:0,y:1,z:0),b = TechnicalPoint3(x:2,y:1,z:0),c = TechnicalPoint3(x:2,y:3,z:2)
        let duplicate = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:[a,b,c,a,b,c],triangleIndices:[0,1,2,3,4,5],faceClasses:[3,3])
        let invalid = TechnicalMeshSnapshot.Patch(anchorID:UUID(),vertices:[a,b,.init(x:Double.nan,y:3,z:2)],triangleIndices:[0,1,2],faceClasses:[3])
        for patch in [duplicate,invalid] {
            let result = ArchitecturalMeshFaces.extract(.init(timestamp:0,patches:[patch],alignmentVerified:true,truncated:false))
            XCTAssertTrue(result.faces.isEmpty);XCTAssertEqual(result.rejectedComponents,1)
        }
    }
}

extension ArchitecturalMeshFacesTests {
    func testGableReconstructsFromRepeatedTriangleVerticesAndMissingRoofWithholdsVolume() throws {
        typealias P = TechnicalPoint3
        func p(_ x:Double,_ y:Double,_ z:Double) -> P { .init(x:x,y:y,z:z) }
        let a=p(0,0,0),b=p(4,0,0),c=p(4,1,0),d=p(2,3,0),e=p(0,1,0)
        let A=p(0,0,5),B=p(4,0,5),C=p(4,1,5),D=p(2,3,5),E=p(0,1,5)
        let surfaces:[([P],UInt8)] = [([a,b,c,d,e],1),([E,D,C,B,A],1),([a,A,B,b],2),([b,B,C,c],1),([c,C,D,d],3),([d,D,E,e],3),([e,E,A,a],1)]
        let anchor = UUID()
        func mesh(omit:Int? = nil) -> TechnicalMeshSnapshot {
            var vertices:[P] = [],indices:[UInt32] = [],classes:[UInt8] = []
            for (index,surface) in surfaces.enumerated() where index != omit {
                for i in 1..<(surface.0.count-1) {
                    let start = UInt32(vertices.count)
                    vertices += [surface.0[0],surface.0[i],surface.0[i+1]]
                    indices += [start,start+1,start+2];classes.append(surface.1)
                }
            }
            return .init(timestamp:0,patches:[.init(anchorID:anchor,vertices:vertices,triangleIndices:indices,faceClasses:classes)],alignmentVerified:true,truncated:false)
        }
        let source = mesh(),reconstructed = ArchitecturalMeshFaces.extract(source)
        XCTAssertEqual(reconstructed.rejectedComponents,0)
        XCTAssertEqual(reconstructed.faces.count,7)
        let envelope = ArchitecturalEnvelope(faces:reconstructed.faces)
        XCTAssertEqual(try XCTUnwrap(envelope.analyze().volume),40,accuracy:1e-8)
        let slopes = reconstructed.faces.filter {$0.kind == .slope}
        XCTAssertEqual(slopes.count,2)
        for face in slopes { XCTAssertEqual(try XCTUnwrap(face.slopeFromHorizontal),45,accuracy:1e-8) }
        XCTAssertEqual(reconstructed.faces.filter {$0.kind == .wall && $0.vertices.count == 5}.count,2)
        let junctions = envelope.junctionMeasurements()
        XCTAssertEqual(junctions.first(where:{$0.kind == "Ridge"})?.heightAboveFloor,3)
        XCTAssertEqual(junctions.filter {$0.kind == "Wall-to-slope"}.count,2)
        XCTAssertEqual(reconstructed.faces,ArchitecturalMeshFaces.extract(source).faces)
        let incomplete = ArchitecturalEnvelope(faces:ArchitecturalMeshFaces.extract(mesh(omit:4)).faces)
        XCTAssertNil(incomplete.analyze().volume)
        XCTAssertTrue(incomplete.analyze().missingOrInferredBoundary)
    }
}
