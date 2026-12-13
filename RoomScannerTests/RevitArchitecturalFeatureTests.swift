import XCTest
@testable import RoomScanner

final class RevitArchitecturalFeatureTests:XCTestCase {
    private func floor() -> ProjectLayoutRevision.Floor {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Room")
        let beam = ArchitecturalFeature(id:UUID(),kind:.overheadBeam,source:.manuallyConfirmed,
            footprint:[.init(x:0,y:0),.init(x:2,y:0),.init(x:2,y:0.2),.init(x:0,y:0.2)],
            bottomAboveFloor:2,topAboveFloor:2.5,sourceElementIDs:[room.walls[0].id])
        return .init(id:UUID(),name:"First",order:1,elevation:3.2,house:House(room:room),sources:[],architecturalFeatures:[beam])
    }
    func testBeamIFCUsesConfirmedIntervalIdentityAndNullAccuracyInBothSchemas() throws {
        let floor = floor(),original = floor
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let model = IFCModel(options:options,key:floor.id.uuidString,name:"House")
            _ = model.storey(floor.order,elevation:3.2,method:"Confirmed")
            RevitArchitecturalFeatureMapper.map(floor,model:model);model.finish()
            let text = String(decoding:model.writer.data(timestamp:options.timestamp),as:UTF8.self)
            XCTAssertEqual(text.components(separatedBy:"=IFCBEAM(").count-1,1)
            XCTAssertTrue(text.contains("(0.,0.,5.2)"),text)
            XCTAssertTrue(text.components(separatedBy:"\n").contains { $0.contains("=IFCEXTRUDEDAREASOLID(") && $0.hasSuffix(",0.5);") })
            XCTAssertTrue(text.contains("'AccuracyMm',$,$,$"))
            XCTAssertTrue(text.contains("'DeviceValidationPending',$,IFCBOOLEAN(.T.),$"))
            XCTAssertTrue(text.contains(try XCTUnwrap(floor.architecturalFeatures?.first?.id).uuidString))
            XCTAssertEqual(String(decoding:model.writer.data(timestamp:options.timestamp),as:UTF8.self),text)
        }
        XCTAssertEqual(floor,original)
    }
    func testMissingBeamHeightWarnsWithoutInventingGeometry() {
        var floor = floor();floor.architecturalFeatures?[0].topAboveFloor = nil
        let model = IFCModel(options:.init(),key:floor.id.uuidString,name:"House")
        RevitArchitecturalFeatureMapper.map(floor,model:model)
        XCTAssertEqual(model.warnings.count,1)
        XCTAssertFalse(String(decoding:model.writer.data(timestamp:"2000-01-01T00:00:00"),as:UTF8.self).contains("=IFCBEAM("))
        XCTAssertTrue(ProjectFloorReview.messages(floor).contains { $0.contains("3D solid is omitted") })
    }
    func testArchitectureToggleAlsoExcludesAcceptedBeamAndStairAdditions() throws {
        let floor = floor()
        var options = RevitExportOptions();options.includeArchitecture = false
        let text = String(decoding:try RevitIFCExporter.export(house:floor.house,options:options,acceptedFloors:[floor]),as:UTF8.self)
        XCTAssertFalse(text.contains("=IFCBEAM("));XCTAssertFalse(text.contains("=IFCWALL("))
        XCTAssertFalse(text.contains("=IFCSLAB("));XCTAssertFalse(text.contains("=IFCSTAIR("))
    }
}

extension RevitArchitecturalFeatureTests {
    func testPillarHasOneColumnProductAndRetainsConfirmedHeightInBothSchemas() throws {
        var floor = floor();floor.architecturalFeatures?[0].kind = .column
        floor.architecturalFeatures?[0].bottomAboveFloor = 0
        floor.architecturalFeatures?[0].topAboveFloor = 2.8
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let model = IFCModel(options:options,key:floor.id.uuidString,name:"Commercial building")
            _ = model.storey(floor.order,elevation:3.2,method:"Confirmed")
            RevitArchitecturalFeatureMapper.map(floor,model:model);model.finish()
            let data = model.writer.data(timestamp:options.timestamp),text = String(decoding:data,as:UTF8.self)
            XCTAssertEqual(text.components(separatedBy:"=IFCCOLUMN(").count-1,1)
            XCTAssertFalse(text.contains("=IFCBEAM("));XCTAssertTrue(text.contains("(0.,0.,3.2)"))
            if let inspection = ProcessInfo.processInfo.environment["DWALK_MEMBER_INSPECTION"] {
                let root = URL(fileURLWithPath:inspection,isDirectory:true)
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                try data.write(to:root.appendingPathComponent(schema == .ifc4 ? "pillar-ifc4.ifc" : "pillar-ifc2x3.ifc"))
            }
        }
    }
}
