import XCTest
@testable import RoomScanner
final class InclinedOpeningTests:XCTestCase {
    func testInclinedWindowDimensionsAreNotProjectedDimensions() throws {
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let d = 1/sqrt(2.0)
        let opening = InclinedOpening(id:UUID(),hostFaceID:face.id,corners:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:1.2+d,z:0.2+d),.init(x:1,y:1.2+d,z:0.2+d)],confirmed:true)
        let result = try opening.measure(host:face)
        XCTAssertEqual(result.width,1,accuracy:1e-8);XCTAssertEqual(result.height,1,accuracy:1e-8)
        XCTAssertEqual(result.projectedBoundary[1].distance(to:result.projectedBoundary[2]),d,accuracy:1e-8)
        var missing = opening;missing.corners.removeLast()
        XCTAssertThrowsError(try missing.measure(host:face))
        var floating = opening;floating.corners[0].y += 0.2
        XCTAssertThrowsError(try floating.measure(host:face))
    }
}

extension InclinedOpeningTests {
    func testDetectedRoofWindowRequiresUniqueObservedInclinedHost() {
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let observation = ArchitecturalEnvelope.Face(id:UUID(),kind:.window,vertices:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:2.2,z:1.2),.init(x:1,y:2.2,z:1.2)],inferred:false)
        let proposals = InclinedOpening.proposals(observations:[observation],envelope:.init(faces:[host]))
        XCTAssertEqual(proposals.count,1);XCTAssertEqual(proposals.first?.id,observation.id)
        XCTAssertEqual(proposals.first?.confirmed,false)
        var duplicate = host;duplicate.id = UUID()
        XCTAssertTrue(InclinedOpening.proposals(observations:[observation],envelope:.init(faces:[host,duplicate])).isEmpty)
        var furniture = observation;furniture.kind = .overhead
        XCTAssertTrue(InclinedOpening.proposals(observations:[furniture],envelope:.init(faces:[host])).isEmpty)
    }
}

extension InclinedOpeningTests {
    func testConcavePolygonWindowRetainsEveryCornerAndCutsOnlyItsArea() throws {
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.ceiling,vertices:[.init(x:0,y:3,z:0),.init(x:4,y:3,z:0),.init(x:4,y:3,z:4),.init(x:0,y:3,z:4)],inferred:false)
        let corners:[TechnicalPoint3] = [.init(x:1,y:3,z:1),.init(x:3,y:3,z:1),.init(x:3,y:3,z:2),.init(x:2,y:3,z:2),.init(x:2,y:3,z:3),.init(x:1,y:3,z:3)]
        let window = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:corners,confirmed:true,polygonal:true)
        let measurement = try window.measure(host:host)
        XCTAssertTrue(measurement.usesBoundingSpans)
        XCTAssertEqual(measurement.width,2,accuracy:1e-8);XCTAssertEqual(measurement.height,2,accuracy:1e-8)
        let remaining = try EnvelopeOpeningCuts.polygons(face:host,openings:[window])
        let area = remaining.reduce(0.0) { $0+ArchitecturalEnvelope.Face(id:UUID(),kind:.ceiling,vertices:$1,inferred:false).area }
        XCTAssertEqual(area,13,accuracy:1e-8)
        let decoded = try JSONDecoder().decode(InclinedOpening.self,from:JSONEncoder().encode(window))
        XCTAssertEqual(decoded,window)
        let obj = String(decoding:try EnvelopeOBJWriter.data(.init(faces:[host]),openings:[window]),as:UTF8.self)
        let line = try XCTUnwrap(obj.split(separator:"\n").last(where:{$0.hasPrefix("l ")}))
        XCTAssertEqual(line.split(separator:" ").count,8)
        var legacy = window;legacy.polygonal = nil
        XCTAssertThrowsError(try legacy.measure(host:host))
        var crossed = window;crossed.corners = [.init(x:1,y:3,z:1),.init(x:3,y:3,z:3),.init(x:1,y:3,z:3),.init(x:3,y:3,z:1)]
        XCTAssertThrowsError(try crossed.measure(host:host))
    }
    func testPolygonDoorRequiresVerticalObservedHostAndExplicitShape() throws {
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:3,z:0),.init(x:0,y:3,z:0)],inferred:false)
        let corners:[TechnicalPoint3] = [.init(x:1,y:0,z:0),.init(x:2,y:0,z:0),.init(x:2,y:2,z:0),.init(x:1.5,y:2.5,z:0),.init(x:1,y:2,z:0)]
        let door = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:corners,confirmed:true,polygonal:true,elementKind:.door)
        XCTAssertTrue(door.isDoor);XCTAssertNoThrow(try door.measure(host:host))
        for start in corners.indices {
            var reordered = door;reordered.corners = Array(corners[start...])+Array(corners[..<start])
            let value = try reordered.measure(host:host)
            XCTAssertEqual(value.width,1,accuracy:1e-8);XCTAssertEqual(value.height,2.5,accuracy:1e-8)
        }
        let observed = ArchitecturalEnvelope.Face(id:door.id,kind:.door,vertices:corners,inferred:false)
        let proposals = InclinedOpening.proposals(observations:[observed],envelope:.init(faces:[host]),includeVerticalHosts:true)
        XCTAssertEqual(proposals.count,1);XCTAssertTrue(try XCTUnwrap(proposals.first).isDoor)
        var falseHost = host;falseHost.kind = .slope
        XCTAssertThrowsError(try door.measure(host:falseHost))
    }
}
