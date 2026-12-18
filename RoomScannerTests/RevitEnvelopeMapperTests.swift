import XCTest
import PDFKit
import ImageIO
@testable import RoomScanner
final class RevitEnvelopeMapperTests:XCTestCase {
    func testClosedGableIFCSpaceInspectionFixture() throws {
        guard let destination = ProcessInfo.processInfo.environment["DWALK_CLOSED_GABLE_INSPECTION"] else {
            throw XCTSkip("Set an explicit local destination for closed-gable IFC volume inspection")
        }
        typealias P = TechnicalPoint3
        func p(_ x:Double,_ y:Double,_ z:Double) -> P { .init(x:x,y:y,z:z) }
        let a=p(0,0,0),b=p(4,0,0),c=p(4,1,0),d=p(2,3,0),e=p(0,1,0)
        let A=p(0,0,5),B=p(4,0,5),C=p(4,1,5),D=p(2,3,5),E=p(0,1,5)
        func f(_ k:ArchitecturalEnvelope.Face.Kind,_ v:[P]) -> ArchitecturalEnvelope.Face { .init(id:UUID(),kind:k,vertices:v,inferred:false) }
        let envelope = ArchitecturalEnvelope(faces:[f(.wall,[a,b,c,d,e]),f(.wall,[E,D,C,B,A]),
            f(.floor,[a,A,B,b]),f(.wall,[b,B,C,c]),f(.slope,[c,C,D,d]),f(.slope,[d,D,E,e]),f(.wall,[e,E,A,a])])
        XCTAssertEqual(try XCTUnwrap(envelope.analyze().volume),40,accuracy:1e-8)
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Closed gable")
        room.transform = .identity;room.floorPolygon = [.zero,.init(x:4,y:0),.init(x:4,y:-5),.init(x:0,y:-5)]
        room.walls = [];room.openings = [];room.objects = [];room.ceilingHeight = 1...3
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:0,elevation:0,house:House(room:room),sources:[],envelope:envelope)
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let root = URL(fileURLWithPath:destination,isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        try RevitIFCExporter.export(projectLayout:revision,projectName:"Closed gable").write(to:root.appendingPathComponent("closed-gable.ifc"))
        try RoomPackage.encoder.encode(revision).write(to:root.appendingPathComponent("accepted-layout.json"))
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var upper = floor;upper.elevation = 6
            var options = RevitExportOptions();options.schema = schema
            let upperRevision = ProjectLayoutRevision(projectID:revision.projectID,revision:1,floors:[upper],unresolved:[])
            try RevitIFCExporter.export(projectLayout:upperRevision,projectName:"Upper closed gable",options:options)
                .write(to:root.appendingPathComponent("upper-"+schema.rawValue+".ifc"))
            options.useResolvedArchitecture = false
            let alternate = try RevitIFCExporter.export(projectLayout:upperRevision,projectName:"Upper closed gable",options:options)
            XCTAssertTrue(String(decoding:alternate,as:UTF8.self).contains("IFCFACETEDBREP"))
            try alternate.write(to:root.appendingPathComponent("upper-observed-"+schema.rawValue+".ifc"))
        }
        func qualified(_ candidate:ProjectLayoutRevision.Floor) -> Bool {
            RevitEnvelopeMapper.closedSpaceShape(candidate,model:IFCModel(options:.init(),key:"qualification",name:"Test")) != nil
        }
        XCTAssertTrue(qualified(floor))
        var reversed = floor
        for i in reversed.envelope!.faces.indices { reversed.envelope!.faces[i].vertices.reverse() }
        XCTAssertTrue(qualified(reversed))
        var subdivided = floor
        subdivided.envelope!.faces.remove(at:2)
        subdivided.envelope!.faces += [f(.floor,[a,A,B]),f(.floor,[a,B,b])]
        XCTAssertEqual(try XCTUnwrap(subdivided.envelope?.analyze().volume),40,accuracy:1e-8)
        XCTAssertTrue(qualified(subdivided))
        var incomplete = floor;incomplete.envelope?.faces.removeLast()
        XCTAssertFalse(qualified(incomplete))
        var inferred = floor;inferred.envelope?.faces[0].inferred = true
        XCTAssertFalse(qualified(inferred))
        var mismatch = floor;mismatch.house.stories[0].rooms[0].transform.translation.x = 1
        XCTAssertFalse(qualified(mismatch))
        var multiple = floor;var extra = room;extra.id = UUID()
        multiple.house.stories[0].rooms.append(extra)
        XCTAssertFalse(qualified(multiple))
        for candidate in [incomplete,inferred,mismatch,multiple] {
            let unqualifiedRevision = ProjectLayoutRevision(projectID:revision.projectID,revision:1,floors:[candidate],unresolved:[])
            let output = try RevitIFCExporter.export(projectLayout:unqualifiedRevision,projectName:"Unqualified")
            XCTAssertFalse(String(decoding:output,as:UTF8.self).contains("'NetVolume'"))
            XCTAssertTrue(String(decoding:output,as:UTF8.self).contains("surrogate volume"))
        }
        XCTAssertTrue(String(decoding:try RevitIFCExporter.export(projectLayout:revision,projectName:"Qualified"),as:UTF8.self)
            .contains("IFCQUANTITYVOLUME('NetVolume',$,$,40."))
        // Independent reader must additionally require one 40 m³ space. Export
        // generation alone is deliberately not asserted as volume acceptance.
    }
    func testMultipleObservedClosedAtticShellsExportSeparateQualifiedVolumes() throws {
        typealias P = TechnicalPoint3
        func p(_ x:Double,_ y:Double,_ z:Double) -> P { .init(x:x,y:y,z:z) }
        let a=p(0,0,0),b=p(4,0,0),c=p(4,1,0),d=p(2,3,0),e=p(0,1,0)
        let A=p(0,0,5),B=p(4,0,5),C=p(4,1,5),D=p(2,3,5),E=p(0,1,5)
        func f(_ k:ArchitecturalEnvelope.Face.Kind,_ v:[P]) -> ArchitecturalEnvelope.Face { .init(id:UUID(),kind:k,vertices:v,inferred:false) }
        let shell = [f(.wall,[a,b,c,d,e]),f(.wall,[E,D,C,B,A]),f(.floor,[a,A,B,b]),
            f(.wall,[b,B,C,c]),f(.slope,[c,C,D,d]),f(.slope,[d,D,E,e]),f(.wall,[e,E,A,a])]
        var room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"First attic")
        room.transform = .identity;room.floorPolygon = [.zero,.init(x:4,y:0),.init(x:4,y:-5),.init(x:0,y:-5)]
        room.walls = [];room.openings = [];room.objects = [];room.ceilingHeight = 1...3
        var second = room;second.id = UUID();second.name = "Second attic";second.transform.translation.x = 6
        let shifted = shell.map { face -> ArchitecturalEnvelope.Face in
            var face = face;face.id = UUID();face.vertices = face.vertices.map {p($0.x+6,$0.y,$0.z)};return face
        }
        let house = House(id:UUID(),name:"Two attics",stories:[.init(index:0,rooms:[room,second])])
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:0,elevation:6,house:house,sources:[],envelope:.init(faces:shell+shifted))
        let original = floor
        var single = floor;single.house = House(room:room);single.envelope = .init(faces:shell)
        let cut = Segment2D(start:.init(x:0,y:-2.5),end:.init(x:4,y:-2.5))
        let section = try XCTUnwrap(single.envelope).section(along:cut,openings:[],elevation:6)
        XCTAssertEqual(section.lines.count,5)
        let heights = section.lines.flatMap {[$0.segment.start.y,$0.segment.end.y]}
        XCTAssertEqual(try XCTUnwrap(heights.min()),6,accuracy:1e-8)
        XCTAssertEqual(try XCTUnwrap(heights.max()),9,accuracy:1e-8)
        let roofID = shell[4].id
        let window = InclinedOpening(id:UUID(),hostFaceID:roofID,corners:[p(2.5,2.5,2),p(3.5,1.5,2),p(3.5,1.5,3),p(2.5,2.5,3)],confirmed:true)
        let windowCut = try XCTUnwrap(single.envelope).section(along:cut,openings:[window],elevation:6)
        let roofLines = windowCut.lines.filter {$0.faceID == roofID}
        XCTAssertEqual(roofLines.count,2)
        XCTAssertEqual(windowCut.openingCuts.count,1)
        XCTAssertEqual(windowCut.openingCuts.first?.openingID,window.id)
        XCTAssertEqual(roofLines.reduce(0){$0+$1.segment.length},sqrt(2),accuracy:1e-8)
        single.inclinedOpenings = [window]
        let drawing = try ProjectDrawingSet.pdf(.init(projectID:UUID(),revision:1,floors:[single],unresolved:[]),projectName:"Attic",locale:Locale(identifier:"en"),unit:.meters)
        let drawingPDF = try XCTUnwrap(PDFDocument(data:drawing))
        XCTAssertEqual(drawingPDF.pageCount,3)
        let sectionRevision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[single],unresolved:[])
        let customPDF = try ProjectDrawingSet.pdf(sectionRevision,projectName:"Custom",locale:Locale(identifier:"en"),unit:.meters,sectionCuts:[single.id:[cut]])
        XCTAssertEqual(PDFDocument(data:customPDF)?.pageCount,2)
        let planPDF = try ProjectDrawingSet.pdf(sectionRevision,projectName:"Plan",locale:Locale(identifier:"en"),unit:.meters,includeSections:false)
        XCTAssertEqual(PDFDocument(data:planPDF)?.pageCount,1)
        let preview = try ProjectDrawingSet.previewPage(sectionRevision,floorID:single.id,projectName:"Preview",preset:.init(),locale:Locale(identifier:"en"),unit:.meters,pageIndex:1)
        XCTAssertEqual(preview.pageCount,3);XCTAssertEqual(preview.pageIndex,1)
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithData(preview.png as CFData,nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource,0,nil))
        XCTAssertEqual(image.width,842);XCTAssertEqual(image.height,595)
        let customPreview = try ProjectDrawingSet.previewPage(sectionRevision,floorID:single.id,projectName:"Preview",preset:.init(),locale:Locale(identifier:"en"),unit:.meters,pageIndex:1,sectionCuts:[single.id:[cut]])
        XCTAssertEqual(customPreview.pageCount,2)
        let disabledPreview = try ProjectDrawingSet.previewPage(sectionRevision,floorID:single.id,projectName:"Preview",preset:.init(),locale:Locale(identifier:"en"),unit:.meters,pageIndex:9,includeSections:false)
        XCTAssertEqual(disabledPreview.pageCount,1);XCTAssertEqual(disabledPreview.pageIndex,0)
        XCTAssertNotEqual(preview.png,disabledPreview.png)
        XCTAssertThrowsError(try ProjectDrawingSet.previewPage(sectionRevision,floorID:single.id,projectName:"Preview",preset:.init(),locale:Locale(identifier:"en"),unit:.meters,pageIndex:-1))
        XCTAssertThrowsError(try ProjectDrawingSet.pdf(sectionRevision,projectName:"Missed cut",locale:Locale(identifier:"en"),unit:.meters,sectionCuts:[single.id:[.init(start:.init(x:-100,y:-100),end:.init(x:-99,y:-100))]])) { error in
            XCTAssertTrue(error.localizedDescription.contains("drawable observed section"))
        }
        let diagonal = Segment2D(start:.init(x:0,y:-5),end:.init(x:4,y:0))
        let diagonalSection = try XCTUnwrap(single.envelope).section(along:diagonal,openings:[],elevation:6)
        let reversedSection = try XCTUnwrap(single.envelope).section(along:.init(start:diagonal.end,end:diagonal.start),openings:[],elevation:6)
        let lengths = diagonalSection.lines.map {$0.segment.length}.sorted(),reverseLengths = reversedSection.lines.map {$0.segment.length}.sorted()
        XCTAssertEqual(lengths.count,reverseLengths.count)
        for (a,b) in zip(lengths,reverseLengths) { XCTAssertEqual(a,b,accuracy:1e-8) }
        XCTAssertEqual(drawingPDF.page(at:1)?.bounds(for:.mediaBox).size,CGSize(width:842,height:595))
        XCTAssertTrue(drawingPDF.page(at:1)?.string?.contains("Cut location") == true)
        XCTAssertTrue(drawingPDF.page(at:1)?.string?.contains("Opening") == true)
        XCTAssertTrue(drawingPDF.page(at:1)?.string?.contains("1:25") == true)
        XCTAssertTrue(drawingPDF.page(at:2)?.string?.contains("Physical accuracy unknown") == true)
        var tall = single
        tall.envelope?.faces = shell.map { face in
            var face = face;face.vertices = face.vertices.map {p($0.x,$0.y*10,$0.z)};return face
        }
        tall.inclinedOpenings = []
        let tallRevision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[tall],unresolved:[])
        let selectedScale = ProjectSheetPreset(scaleDenominator:50)
        XCTAssertNoThrow(try ProjectDrawingSet.pdf(tallRevision,projectName:"Tall attic",preset:selectedScale,locale:Locale(identifier:"en"),unit:.meters,includeSections:false))
        XCTAssertThrowsError(try ProjectDrawingSet.pdf(tallRevision,projectName:"Tall attic",preset:selectedScale,locale:Locale(identifier:"en"),unit:.meters))
        if let path = ProcessInfo.processInfo.environment["DWALK_MULTISHELL_INSPECTION"] {
            let root = URL(fileURLWithPath:path,isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
            try drawing.write(to:root.appendingPathComponent("sections.pdf"))
            let provider = try XCTUnwrap(CGDataProvider(data:drawing as CFData)),document = try XCTUnwrap(CGPDFDocument(provider))
            let page = try XCTUnwrap(document.page(at:2)),rect = CGRect(x:0,y:0,width:1200,height:850)
            let context = try XCTUnwrap(CGContext(data:nil,width:1200,height:850,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(CGColor(gray:1,alpha:1));context.fill(rect)
            context.concatenate(page.getDrawingTransform(.mediaBox,rect:rect,rotate:0,preserveAspectRatio:true));context.drawPDFPage(page)
            let png = try XCTUnwrap(PlanRenderer.encodePNG(XCTUnwrap(context.makeImage())))
            try png.write(to:root.appendingPathComponent("section.png"))
        }
        XCTAssertEqual(floor,original)
        func spaces(_ candidate:ProjectLayoutRevision.Floor) -> [UUID:RevitEnvelopeMapper.ClosedSpace] {
            RevitEnvelopeMapper.closedSpaces(candidate,model:IFCModel(options:.init(),key:"rooms",name:"Rooms"))
        }
        let qualified = spaces(floor)
        XCTAssertEqual(Set(qualified.keys),Set([room.id,second.id]))
        XCTAssertEqual(try XCTUnwrap(qualified[room.id]).volume,40,accuracy:1e-8)
        XCTAssertEqual(try XCTUnwrap(qualified[second.id]).volume,40,accuracy:1e-8)
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            for resolved in [true,false] {
                var options = RevitExportOptions();options.schema = schema;options.useResolvedArchitecture = resolved
                let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
                let output = try RevitIFCExporter.export(projectLayout:revision,projectName:"Two attics",options:options)
                let text = String(decoding:output,as:UTF8.self)
                XCTAssertEqual(text.components(separatedBy:"IFCQUANTITYVOLUME('NetVolume',$,$,40.").count-1,2)
                XCTAssertEqual(text.components(separatedBy:"=IFCFACETEDBREP(").count-1,2)
                XCTAssertFalse(text.contains("surrogate volume"))
                if let path = ProcessInfo.processInfo.environment["DWALK_MULTISHELL_INSPECTION"] {
                    let root = URL(fileURLWithPath:path,isDirectory:true)
                    try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                    try output.write(to:root.appendingPathComponent(schema.rawValue+(resolved ? "-resolved" : "-alternate")+".ifc"))
                    try RoomPackage.encoder.encode(revision).write(to:root.appendingPathComponent("accepted-layout.json"))
                }
            }
        }
        let volumeLines = ProjectQuantitiesCSV.observedVolumeLines(floor,locale:Locale(identifier:"en"))
        XCTAssertEqual(volumeLines.filter {$0.contains("40.000")}.count,2)
        XCTAssertTrue(volumeLines.last?.contains("physical accuracy unknown") == true)
        let report = ProjectReport(name:"Two attics",generatedAt:Date(),notes:"",scans:[.init(title:floor.name,house:floor.architecturalHouse,detailLines:volumeLines)],photos:[],unresolved:[])
        let pdf = try ProjectReportRenderer.pdf(report,locale:Locale(identifier:"en"),includePhotos:false)
        let pdfText = try XCTUnwrap(PDFDocument(data:pdf)?.string)
        XCTAssertTrue(pdfText.contains("Observed enclosed volume"))
        XCTAssertEqual(pdfText.components(separatedBy:"40.000").count-1,2)
        let german = ProjectQuantitiesCSV.observedVolumeLines(floor,locale:Locale(identifier:"de"))
        XCTAssertEqual(german.filter {$0.contains("40,000")}.count,2)
        XCTAssertTrue(german.first?.contains("Beobachtetes umschlossenes Volumen") == true)
#if os(macOS)
        // Exercise the actual accepted-layout archive route, not only the PDF
        // helper, and read the published floor report with PDFKit.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:directory) }
        let zip = directory.appendingPathComponent("Observed.zip"),unpacked = directory.appendingPathComponent("unpacked")
        let accepted = ProjectLayoutRevision(projectID:UUID(),revision:3,floors:[floor],unresolved:[])
        try ProjectLayoutExporter.write(accepted,projectName:"Observed",locale:Locale(identifier:"en"),unit:.meters,floorFolders:true,selection:.reports,to:zip)
        let unzip = Process();unzip.executableURL = URL(fileURLWithPath:"/usr/bin/unzip");unzip.arguments = ["-q",zip.path,"-d",unpacked.path]
        try unzip.run();unzip.waitUntilExit();XCTAssertEqual(unzip.terminationStatus,0)
        let invalid = directory.appendingPathComponent("invalid.zip"),retained = Data("retained existing export".utf8)
        try retained.write(to:invalid)
        XCTAssertThrowsError(try ProjectLayoutExporter.write(sectionRevision,projectName:"Observed",locale:Locale(identifier:"en"),unit:.meters,sectionCuts:[UUID():[cut]],selection:.pdf,to:invalid))
        XCTAssertEqual(try Data(contentsOf:invalid),retained)
        let customZip = directory.appendingPathComponent("custom.zip"),customOut = directory.appendingPathComponent("custom")
        try ProjectLayoutExporter.write(sectionRevision,projectName:"Custom",locale:Locale(identifier:"en"),unit:.meters,sectionCuts:[single.id:[cut]],floorFolders:true,selection:.pdf,to:customZip)
        let extract = Process();extract.executableURL = URL(fileURLWithPath:"/usr/bin/unzip");extract.arguments = ["-q",customZip.path,"-d",customOut.path]
        try extract.run();extract.waitUntilExit();XCTAssertEqual(extract.terminationStatus,0)
        for path in ["Custom/Floors/00_Attic/00_Attic.pdf","Custom/Custom-Drawings.pdf"] {
            XCTAssertEqual(PDFDocument(url:customOut.appendingPathComponent(path))?.pageCount,2)
        }
        let reportURL = unpacked.appendingPathComponent("Observed/Floors/00_Attic/00_Attic-Report.pdf")
        let publishedText = try XCTUnwrap(PDFDocument(url:reportURL)?.string)
        XCTAssertEqual(publishedText.components(separatedBy:"40.000").count-1,2)
        XCTAssertTrue(publishedText.contains("physical accuracy unknown"))
#endif
        var incomplete = floor;incomplete.envelope?.faces.removeLast()
        XCTAssertTrue(spaces(incomplete).isEmpty)
        XCTAssertTrue(ProjectQuantitiesCSV.observedVolumeLines(incomplete,locale:Locale(identifier:"en")).isEmpty)
        var inferred = floor;inferred.envelope?.faces[0].inferred = true
        XCTAssertTrue(spaces(inferred).isEmpty)
        var mismatch = floor;mismatch.house.stories[0].rooms[1].transform.translation.x += 1
        XCTAssertTrue(spaces(mismatch).isEmpty)
        var duplicate = floor;duplicate.house.stories[0].rooms[1].transform = .identity
        XCTAssertTrue(spaces(duplicate).isEmpty)
        XCTAssertEqual(floor,original)
    }
    func testObservedGableIsSemanticWallWithPolygonSurfaceAndUnknownThickness() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:1,z:0),.init(x:2,y:3,z:0),.init(x:0,y:1,z:0)],inferred:false)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:6,house:House(room:room),sources:[],envelope:.init(faces:[face]))
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
            let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"House",options:options)
            let text = String(decoding:data,as:UTF8.self)
            let record = try XCTUnwrap(text.split(separator:"\n").first {$0.contains(IFCWriter.guid(face.id.uuidString))})
            XCTAssertTrue(record.contains("=IFCWALL("));XCTAssertTrue(record.contains("Interior wall"))
            XCTAssertTrue(text.contains("structural thickness unknown"));XCTAssertTrue(text.contains("IFCFACEBASEDSURFACEMODEL"))
            if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let root = URL(fileURLWithPath:inspection,isDirectory:true)
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                try data.write(to:root.appendingPathComponent("gable-wall-"+schema.rawValue+".ifc"))
            }
        }
        floor.envelope?.faces[0].inferred = true
        let text = String(decoding:try RevitIFCExporter.export(projectLayout:.init(projectID:UUID(),revision:1,floors:[floor],unresolved:[]),projectName:"House"),as:UTF8.self)
        XCTAssertTrue(try XCTUnwrap(text.split(separator:"\n").first {$0.contains(IFCWriter.guid(face.id.uuidString))}).contains("=IFCBUILDINGELEMENTPROXY("))
    }
    func testAtticFaceIdentitySurfaceAndStoreyContainment() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let face = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        var floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[])
        floor.envelope = .init(faces:[face])
        let data = try RevitIFCExporter.export(house:floor.house,envelopeFloor:floor)
        let text = try XCTUnwrap(String(data:data,encoding:.utf8))
        XCTAssertTrue(text.contains("IFCFACEBASEDSURFACEMODEL"))
        XCTAssertTrue(text.contains("IFCCONNECTEDFACESET"))
        XCTAssertTrue(text.contains("IFCRELCONTAINEDINSPATIALSTRUCTURE"))
        XCTAssertTrue(text.contains(IFCWriter.guid(face.id.uuidString)))
        XCTAssertTrue(text.contains(face.id.uuidString))
        XCTAssertEqual(data,try RevitIFCExporter.export(house:floor.house,envelopeFloor:floor))
    }
}

extension RevitEnvelopeMapperTests {
    func testCombinedProjectKeepsNamedStoreysAndStableFloorIdentities() throws {
        let roomA = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Lower room")
        var roomB = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Upper room")
        roomB.id = UUID()
        let lower = ProjectLayoutRevision.Floor(id:UUID(),name:"Keller",order:-1,elevation:-2.8,house:House(room:roomA),sources:[])
        var upper = ProjectLayoutRevision.Floor(id:UUID(),name:"Dachgeschoss",order:3,elevation:6,house:House(room:roomB),sources:[])
        upper.envelope = .init(faces:[.init(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:4,floors:[upper,lower],unresolved:[])
        let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"Villa")
        let text = String(decoding:data,as:UTF8.self)
        let storeys = text.components(separatedBy:"\n").filter { $0.contains("=IFCBUILDINGSTOREY(") }
        XCTAssertEqual(storeys.count,2)
        XCTAssertTrue(storeys[0].contains("Keller"));XCTAssertTrue(storeys[0].contains("-2.8"))
        XCTAssertTrue(storeys[1].contains("Dachgeschoss"));XCTAssertTrue(storeys[1].contains(",6."))
        XCTAssertTrue(storeys[0].contains(IFCWriter.guid(lower.id.uuidString)))
        XCTAssertTrue(storeys[1].contains(IFCWriter.guid(upper.id.uuidString)))
        XCTAssertTrue(text.contains(roomA.id.uuidString));XCTAssertTrue(text.contains(roomB.id.uuidString))
        XCTAssertEqual(data,try RevitIFCExporter.export(projectLayout:revision,projectName:"Villa"))
        if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
            let root = URL(fileURLWithPath:inspection,isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
            try data.write(to:root.appendingPathComponent("combined-project.ifc"))
        }
    }
}

extension RevitEnvelopeMapperTests {
    func testRoofWindowIsSemanticAndVoidsItsObservedHost() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Attic")
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.slope,vertices:[.init(x:0,y:1,z:0),.init(x:4,y:1,z:0),.init(x:4,y:3,z:2),.init(x:0,y:3,z:2)],inferred:false)
        let window = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:[.init(x:1,y:1.2,z:0.2),.init(x:2,y:1.2,z:0.2),.init(x:2,y:2.2,z:1.2),.init(x:1,y:2.2,z:1.2)],confirmed:true)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Attic",order:1,elevation:3,house:House(room:room),sources:[],envelope:.init(faces:[host]),inclinedOpenings:[window])
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:2,floors:[floor],unresolved:[])
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let data = try RevitIFCExporter.export(projectLayout:revision,projectName:"Attic",options:options)
            let text = String(decoding:data,as:UTF8.self)
            XCTAssertTrue(text.contains(".ROOF."));XCTAssertTrue(text.contains("IFCRELVOIDSELEMENT"));XCTAssertTrue(text.contains("IFCRELFILLSELEMENT"))
            XCTAssertTrue(text.contains(IFCWriter.guid(window.id.uuidString)))
            XCTAssertTrue(text.contains("HostFaceID"));XCTAssertTrue(text.contains("structural thickness unknown"))
            if let inspection = ProcessInfo.processInfo.environment["DWALK_LAYOUT_INSPECTION"] {
                let root = URL(fileURLWithPath:inspection,isDirectory:true)
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                try data.write(to:root.appendingPathComponent("roof-window-"+schema.rawValue+".ifc"))
            }
        }
    }
}

extension RevitEnvelopeMapperTests {
    func testPolygonDoorExportsAsDoorWithItsOpeningAndBoundingSpanProvenance() throws {
        let room = FloorPlanBuilder().build(from:SyntheticRooms.rectangularRoom().scan,name:"Office")
        let host = ArchitecturalEnvelope.Face(id:UUID(),kind:.wall,vertices:[.init(x:0,y:0,z:0),.init(x:4,y:0,z:0),.init(x:4,y:3,z:0),.init(x:0,y:3,z:0)],inferred:false)
        let door = InclinedOpening(id:UUID(),hostFaceID:host.id,corners:[.init(x:1,y:0,z:0),.init(x:2,y:0,z:0),.init(x:2,y:2,z:0),.init(x:1.5,y:2.5,z:0),.init(x:1,y:2,z:0)],confirmed:true,polygonal:true,elementKind:.door)
        let floor = ProjectLayoutRevision.Floor(id:UUID(),name:"Office",order:0,elevation:0,house:House(room:room),sources:[],envelope:.init(faces:[host]),inclinedOpenings:[door])
        for schema in [RevitExportOptions.Schema.ifc4,.ifc2x3] {
            var options = RevitExportOptions();options.schema = schema
            let data = try RevitIFCExporter.export(house:floor.architecturalHouse,options:options,acceptedFloors:[floor])
            let text = String(decoding:data,as:UTF8.self)
            XCTAssertTrue(text.contains("=IFCDOOR("));XCTAssertTrue(text.contains("=IFCRELFILLSELEMENT("))
            XCTAssertTrue(text.contains("'DimensionsAreOutlineBounds',$,IFCBOOLEAN(.T.),$"))
            if let folder = ProcessInfo.processInfo.environment["DWALK_MEMBER_INSPECTION"] {
                try data.write(to:URL(fileURLWithPath:folder).appendingPathComponent(schema == .ifc4 ? "polygon-door-ifc4.ifc" : "polygon-door-ifc2x3.ifc"))
            }
        }
        let revision = ProjectLayoutRevision(projectID:UUID(),revision:1,floors:[floor],unresolved:[])
        let scene = try ProjectUSDCExporter.makeScene(revision)
        XCTAssertEqual(scene.rootNode.childNode(withName:ProjectUSDCExporter.name("polygon_door_"+door.id.uuidString),recursively:true)?.geometry?.elements.first?.primitiveCount,3)
    }
}
