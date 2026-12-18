import Foundation
import CoreGraphics
import CoreText

struct ProjectSheetPreset:Codable,Equatable {
    var widthPoints:Double = 842
    var heightPoints:Double = 595
    var scaleDenominator:Double? = nil
    var marginPoints:Double = 30
    var showDimensions = true
    var showRoomNames = true
    var valid:Bool { widthPoints.isFinite && heightPoints.isFinite && (200...5000).contains(widthPoints) && (200...5000).contains(heightPoints) && marginPoints.isFinite && marginPoints >= 0 && marginPoints < min(widthPoints,heightPoints)/3 && (scaleDenominator.map { $0.isFinite && $0 > 0 } ?? true) }
    func resolvedScale(_ house:House) -> Double? {
        guard valid else { return nil }
        let title = min(heightPoints*0.16,96)+24
        let extra = showDimensions ? PlanRenderer.dimensionMargin : 0.15
        let candidates = scaleDenominator.map { [$0] } ?? PlanRenderer.standardScales
        return candidates.first { denominator in
            let ppm = PlanRenderer.pointsPerMeter/denominator
            return (house.bounds.width+2*extra)*ppm <= widthPoints-2*marginPoints && (house.bounds.height+2*extra)*ppm <= heightPoints-title-2*marginPoints
        }
    }
    func clips(_ house:House) -> Bool { resolvedScale(house) == nil }

}

enum ProjectDrawingSet {
    static func pdf(_ revision:ProjectLayoutRevision,projectName:String,preset:ProjectSheetPreset = .init(),locale:Locale,unit:MeasurementUnit,includeSections:Bool = true,sectionCuts:[UUID:[Segment2D]] = [:]) throws -> Data {
        try revision.validate()
        guard preset.valid else { throw CocoaError(.fileWriteInvalidFileName) }
        let data = NSMutableData(),size = CGSize(width:preset.widthPoints,height:preset.heightPoints)
        var box = CGRect(origin:.zero,size:size)
        guard let consumer = CGDataConsumer(data:data as CFMutableData),let context = CGContext(consumer:consumer,mediaBox:&box,[kCGPDFContextTitle:projectName,kCGPDFContextCreator:"dWalkScan"] as CFDictionary) else { throw CocoaError(.fileWriteUnknown) }
        var renderer = PlanRenderer();renderer.options.locale = locale;renderer.options.unit = unit
        renderer.options.showScaleBar = true
        renderer.options.showNorthCompass = true
        renderer.options.showObjectLabels = false
        renderer.options.avoidRoomLabelCollisions = true
        renderer.options.roomLabelOverflowSchedule = true
        renderer.options.showLabelBackground = true
        renderer.options.sheetMarginPoints = preset.marginPoints
        renderer.options.showDimensions = preset.showDimensions;renderer.options.showRoomLabels = preset.showRoomNames
        for floor in revision.floors.sorted(by:{ $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }) {
            let floorKey = floor.id.uuidString
            let alignRadians = (UserDefaults.standard.object(forKey:"plan.align."+floorKey) as? Double).flatMap { $0.isFinite ? $0 : nil } ?? 0
            let northDegrees = (UserDefaults.standard.object(forKey:"plan.north."+floorKey) as? Double).flatMap { $0.isFinite ? $0 : nil } ?? 0
            let alignedHouse = abs(alignRadians) > 1e-6 ? RoomFeatureAlignment.rotatedPreview(floor.architecturalHouse,radians:alignRadians) : floor.architecturalHouse
            guard let scale = preset.resolvedScale(alignedHouse) else { throw CocoaError(.fileWriteInvalidFileName) }
            renderer.options.fixedScaleDenominator = scale
            renderer.options.northAngleRadians = northDegrees * .pi / 180 - alignRadians
            var house = alignedHouse
            house.name = projectName+" — "+floor.name+(floor.elevation.map { " ("+MeasurementFormat.length($0,unit:unit,locale:locale)+")" } ?? " (elevation unknown)")
            if abs(alignRadians) > 1e-6 {
                let transform = Transform2D(translation:.zero,rotation:alignRadians)
                renderer.options.architecturalFeatures = (floor.architecturalFeatures ?? []).map { feature in
                    var value = feature;value.footprint = feature.footprint.map(transform.apply);return value
                }
                renderer.options.roofWindows = (floor.inclinedOpenings ?? []).map { opening in
                    var value = opening
                    value.corners = opening.corners.map { point in
                        let rotated = transform.apply(.init(x:point.x,y:-point.z))
                        return .init(x:rotated.x,y:point.y,z:-rotated.y)
                    }
                    return value
                }
            } else {
                renderer.options.architecturalFeatures = floor.architecturalFeatures ?? []
                renderer.options.roofWindows = floor.inclinedOpenings ?? []
            }
            renderer.options.reviewNotice = ProjectFloorReview.drawingNotice(floor,locale:locale)
            context.beginPDFPage(nil)
            let overflow = renderer.draw(house,in:context,size:size)
            context.endPDFPage()
            if !overflow.isEmpty { drawRoomKey(overflow,floorName:floor.name,context:context,size:size,margin:preset.marginPoints,locale:locale) }
            if includeSections { try drawEnvelopeSections(floor,context:context,size:size,margin:preset.marginPoints,scaleDenominator:preset.scaleDenominator,customCuts:sectionCuts[floor.id],locale:locale,unit:unit) }
        }
        context.closePDF();return data as Data
    }
    private static func drawEnvelopeSections(_ floor:ProjectLayoutRevision.Floor,context:CGContext,size:CGSize,margin:Double,scaleDenominator:Double?,customCuts:[Segment2D]?,locale:Locale,unit:MeasurementUnit) throws {
        guard let envelope = floor.envelope,!envelope.faces.isEmpty else { return }
        let house = floor.architecturalHouse,b = house.bounds
        guard !b.isEmpty else { return }
        let inset = max(20,CGFloat(margin)),width = size.width-2*inset
        func text(_ value:String,_ x:CGFloat,_ y:CGFloat,_ fontSize:CGFloat = 9,_ maxWidth:CGFloat? = nil) {
            let font = CTFontCreateWithName("Helvetica" as CFString,fontSize,nil)
            let attributes:[NSAttributedString.Key:Any] = [.font:font,.foregroundColor:CGColor(gray:0.08,alpha:1)]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string:value,attributes:attributes))
            let token = CTLineCreateWithAttributedString(NSAttributedString(string:"…",attributes:attributes))
            context.textMatrix = .identity;context.textPosition = .init(x:x,y:y)
            CTLineDraw(CTLineCreateTruncatedLine(line,Double(maxWidth ?? width),.end,token) ?? line,context)
        }
        if (floor.architecturalFeatures ?? []).contains(where:{$0.kind == .stairOpening}) {
            context.beginPDFPage(nil)
            text(floor.name,inset,size.height-inset-12,12)
            text(AppLanguage.text("Sections require stair-void review.",locale:locale),inset,size.height-inset-36)
            context.endPDFPage();return
        }
        let selected = customCuts ?? [.init(start:.init(x:b.minX,y:b.center.y),end:.init(x:b.maxX,y:b.center.y)),
            .init(start:.init(x:b.center.x,y:b.minY),end:.init(x:b.center.x,y:b.maxY))]
        guard (1...8).contains(selected.count) else { throw CocoaError(.fileWriteInvalidFileName) }
        let cuts = selected.enumerated().map { index,cut in
            let letter = String(UnicodeScalar(65+index)!)
            return (letter+"–"+letter,cut)
        }
        for (name,cut) in cuts {
            let section = try envelope.section(along:cut,openings:floor.inclinedOpenings ?? [],elevation:floor.elevation ?? 0)
            let bounds = Rect2D.bounding(section.lines.flatMap {[$0.segment.start,$0.segment.end]})
            guard !section.lines.isEmpty,!bounds.isEmpty else {
                if customCuts != nil { throw NSError(domain:"dWalkScan.Section",code:1,userInfo:[NSLocalizedDescriptionKey:AppLanguage.text("Selected cut does not produce a drawable observed section.",locale:locale)]) }
                continue
            }
            guard size.width>=400,size.height>=320 else { throw NSError(domain:"dWalkScan.Section",code:2,userInfo:[NSLocalizedDescriptionKey:AppLanguage.text("Selected paper is too small for observed sections.",locale:locale)]) }
            let plot = CGRect(x:inset,y:80,width:width,height:size.height-inset-210)
            let candidates = scaleDenominator.map {[$0]} ?? PlanRenderer.standardScales
            guard let denominator = candidates.first(where:{ value in
                let ppm = PlanRenderer.pointsPerMeter/value
                return bounds.width*ppm<=Double(plot.width) && bounds.height*ppm<=Double(plot.height)
            }) else { throw NSError(domain:"dWalkScan.Section",code:3,userInfo:[NSLocalizedDescriptionKey:AppLanguage.text("Selected scale clips this section. Choose a smaller scale or larger paper.",locale:locale)]) }
            let scale = PlanRenderer.pointsPerMeter/denominator
            context.beginPDFPage(nil)
            context.saveGState()
            context.setFillColor(CGColor(gray:1,alpha:1));context.fill(CGRect(origin:.zero,size:size))
            text(floor.name+" — "+AppLanguage.text("Section",locale:locale)+" "+name,inset,size.height-inset-14,13)
            text(AppLanguage.text("Observed envelope section; no hidden construction or thickness inferred.",locale:locale),inset,size.height-inset-34,8,width-160)
            if floor.elevation == nil { text(AppLanguage.text("Building elevation unknown; local floor datum used.",locale:locale),inset,size.height-inset-49,8,width-160) }
            let key = CGRect(x:size.width-inset-140,y:size.height-inset-130,width:140,height:85)
            text(AppLanguage.text("Cut location",locale:locale),key.minX,key.maxY+8,8,140)
            let keyScale = min(Double(key.width)/max(0.01,b.width),Double(key.height)/max(0.01,b.height))
            func keyPoint(_ p:Point2D) -> CGPoint { .init(x:key.midX+(p.x-b.center.x)*keyScale,y:key.midY+(p.y-b.center.y)*keyScale) }
            context.setStrokeColor(CGColor(gray:0.5,alpha:1));context.setLineWidth(0.6)
            for room in house.allRooms {
                let points = room.floorPolygon.map(room.transform.apply)
                guard let first = points.first else { continue }
                context.beginPath();context.move(to:keyPoint(first))
                for point in points.dropFirst() { context.addLine(to:keyPoint(point)) }
                context.closePath();context.strokePath()
            }
            context.setStrokeColor(CGColor(gray:0,alpha:1));context.setLineWidth(1.2)
            context.setLineDash(phase:0,lengths:[4,3])
            context.move(to:keyPoint(cut.start));context.addLine(to:keyPoint(cut.end));context.strokePath()
            text(name,key.minX,key.minY-12,8,140)
            func point(_ p:Point2D) -> CGPoint { .init(x:plot.midX+(p.x-bounds.center.x)*scale,y:plot.midY+(p.y-bounds.center.y)*scale) }
            context.setStrokeColor(CGColor(gray:0.08,alpha:1));context.setLineWidth(1)
            for line in section.lines {
                context.setLineDash(phase:0,lengths:line.inferred ? [4,3] : [])
                context.move(to:point(line.segment.start));context.addLine(to:point(line.segment.end));context.strokePath()
            }
            for opening in section.openingCuts {
                let p = point(opening.segment.midpoint)
                text(AppLanguage.text("Opening",locale:locale),p.x+8,p.y+8,8,min(100,plot.maxX-p.x-8))
            }
            text(MeasurementFormat.length(bounds.width,unit:unit,locale:locale),plot.minX,plot.minY-18,9)
            text(MeasurementFormat.length(bounds.minY,unit:unit,locale:locale)+" → "+MeasurementFormat.length(bounds.maxY,unit:unit,locale:locale),plot.midX,plot.minY-18,9,width/2)
            text(AppLanguage.text("Scale",locale:locale)+" 1:"+denominator.formatted(.number.locale(locale).precision(.fractionLength(0...3))),size.width-inset-140,52,8,140)
            text(AppLanguage.text("Inferred surfaces are dashed. Physical accuracy unknown.",locale:locale),inset,38,8)
            if !section.omittedCoplanar.isEmpty { text(AppLanguage.text("Coincident surfaces omitted; review the cut location.",locale:locale),inset,24,8) }
            context.restoreGState();context.endPDFPage()
        }
    }

    /// Full names/areas are never shrunk away or silently omitted from cramped rooms.
    /// A separate keyed sheet leaves the architectural drawing and fixed scale intact.
    private static func drawRoomKey(_ entries:[PlanRenderer.RoomLabelOverflow],floorName:String,context:CGContext,size:CGSize,margin:Double,locale:Locale) {
        let inset = max(20,CGFloat(margin)),width = size.width-2*inset
        let font = CTFontCreateUIFontForLanguage(.system,10,nil) ?? CTFontCreateWithName("Helvetica" as CFString,10,nil)
        let attributes:[NSAttributedString.Key:Any] = [.font:font,.foregroundColor:CGColor(gray:0.08,alpha:1)]
        var y:CGFloat = 0
        func drawLine(_ line:CTLine,at point:CGPoint) {
            context.textMatrix = .identity;context.textPosition = point;CTLineDraw(line,context)
        }
        func begin() {
            context.beginPDFPage(nil)
            context.setFillColor(CGColor(gray:1,alpha:1));context.fill(CGRect(origin:.zero,size:size))
            let heading = CTLineCreateWithAttributedString(NSAttributedString(string:AppLanguage.text("Room label key",locale:locale),attributes:attributes))
            drawLine(heading,at:CGPoint(x:inset,y:size.height-inset-12))
            let title = CTLineCreateWithAttributedString(NSAttributedString(string:floorName,attributes:attributes))
            let token = CTLineCreateWithAttributedString(NSAttributedString(string:"…",attributes:attributes))
            drawLine(CTLineCreateTruncatedLine(title,Double(width),.end,token) ?? title,at:CGPoint(x:inset,y:size.height-inset-28))
            y = size.height-inset-54
        }
        begin()
        for entry in entries {
            let text = entry.tag+" — "+entry.name+" · "+entry.area
            let attributed = NSAttributedString(string:text,attributes:attributes)
            let typesetter = CTTypesetterCreateWithAttributedString(attributed)
            var start = 0
            while start < attributed.length {
                if y < inset+16 { context.endPDFPage();begin() }
                let count = max(1,CTTypesetterSuggestLineBreak(typesetter,start,Double(width)))
                drawLine(CTTypesetterCreateLine(typesetter,CFRange(location:start,length:count)),at:CGPoint(x:inset,y:y))
                start += count;y -= 15
            }
            y -= 8
        }
        context.endPDFPage()
    }

    struct PreviewPage {
        var png:Data
        var pageCount:Int
        var pageIndex:Int
    }
    /// A bounded raster of one actual drawing-set PDF page, including sections
    /// and room keys. Export PNG behavior remains a separate plan-only choice.
    static func previewPage(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit,pageIndex:Int = 0,includeSections:Bool = true,sectionCuts:[UUID:[Segment2D]] = [:]) throws -> PreviewPage {
        guard pageIndex>=0,let floor = revision.floors.first(where:{$0.id == floorID}) else { throw CocoaError(.fileReadCorruptFile) }
        var sheet = revision;sheet.floors = [floor];sheet.stairLinks = nil
        let data = try pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit,includeSections:includeSections,sectionCuts:sectionCuts)
        guard let provider = CGDataProvider(data:data as CFData),let document = CGPDFDocument(provider),
              (1...1000).contains(document.numberOfPages) else { throw CocoaError(.fileReadCorruptFile) }
        let index = min(pageIndex,document.numberOfPages-1)
        guard let page = document.page(at:index+1) else { throw CocoaError(.fileReadCorruptFile) }
        let paper = page.getBoxRect(.mediaBox).size
        let size = try rasterSize(pageSize:paper,pixelScale:min(1,1200/Double(max(paper.width,paper.height))))
        let width = Int(size.width),height = Int(size.height)
        guard let context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadTooLarge) }
        let rect = CGRect(origin:.zero,size:size)
        context.setFillColor(CGColor(gray:1,alpha:1));context.fill(rect)
        context.concatenate(page.getDrawingTransform(.mediaBox,rect:rect,rotate:0,preserveAspectRatio:true));context.drawPDFPage(page)
        guard let image = context.makeImage(),let png = PlanRenderer.encodePNG(image) else { throw CocoaError(.fileReadCorruptFile) }
        return .init(png:png,pageCount:document.numberOfPages,pageIndex:index)
    }

    static func previewPNG(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit) throws -> Data {
        try png(revision,floorID:floorID,projectName:projectName,preset:preset,locale:locale,unit:unit,pixelScale:min(1,1200/max(preset.widthPoints,preset.heightPoints)))
    }
    /// Floor-plan PNG/preview rasterize the vector plan sheet; additional
    /// observed-section sheets remain in the PDF drawing set. This preserves
    /// floor names, accepted annotations, north/alignment and scale.
    static func png(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit,pixelScale:Double = 4) throws -> Data {
        guard let floor = revision.floors.first(where:{$0.id == floorID}) else { throw CocoaError(.fileReadCorruptFile) }
        var sheet = revision;sheet.floors = [floor];sheet.stairLinks = nil
        let data = try pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit,includeSections:false)
        guard let provider = CGDataProvider(data:data as CFData),let document = CGPDFDocument(provider),document.numberOfPages > 0 else { throw CocoaError(.fileReadCorruptFile) }
        // Include any room-key sheets in the same raster; a marker must never be
        // exported without the full names and areas it references.
        let sheetCount = document.numberOfPages
        guard sheetCount <= 1000,pixelScale.isFinite,pixelScale > 0,pixelScale <= 8 else { throw CocoaError(.fileReadTooLarge) }
        _ = try rasterSize(pageSize:CGSize(width:preset.widthPoints,height:preset.heightPoints),pixelScale:pixelScale)
        let fullHeight = preset.heightPoints*Double(sheetCount)
        let effectiveScale = min(pixelScale,sqrt(16_777_216/(preset.widthPoints*fullHeight)),8192/preset.widthPoints,8192/fullHeight)
        let pixels = CGSize(width:max(1,(preset.widthPoints*effectiveScale).rounded(.down)),height:max(1,(fullHeight*effectiveScale).rounded(.down)))
        let width = Int(pixels.width),height = Int(pixels.height)
        guard let context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadTooLarge) }
        context.setFillColor(CGColor(gray:1,alpha:1));context.fill(CGRect(origin:.zero,size:pixels))
        let sheetHeight = Double(height)/Double(sheetCount)
        for index in 1...sheetCount {
            guard let page = document.page(at:index) else { throw CocoaError(.fileReadCorruptFile) }
            let rect = CGRect(x:0,y:Double(sheetCount-index)*sheetHeight,width:Double(width),height:sheetHeight)
            context.saveGState();context.clip(to:rect)
            context.concatenate(page.getDrawingTransform(.mediaBox,rect:rect,rotate:0,preserveAspectRatio:true))
            context.drawPDFPage(page);context.restoreGState()
        }
        let dpi = CGSize(width:Double(width)/preset.widthPoints*72,height:Double(height)/fullHeight*72)
        guard let image = context.makeImage(),let png = PlanRenderer.encodePNG(image,dpi:dpi) else { throw CocoaError(.fileReadCorruptFile) }
        return png
    }

    /// Bound allocation even for large paper presets. DPI metadata records the
    /// effective density so a raster sheet retains its intended paper size.
    static func rasterSize(pageSize:CGSize,pixelScale:Double) throws -> CGSize {
        let w = Double(pageSize.width),h = Double(pageSize.height)
        guard w.isFinite,h.isFinite,w > 0,h > 0,w <= 5000,h <= 5000,pixelScale.isFinite,pixelScale > 0,pixelScale <= 8 else { throw CocoaError(.fileWriteInvalidFileName) }
        let ratio = min(pixelScale,sqrt(16_777_216/(w*h)),8192/w,8192/h)
        return CGSize(width:max(1,floor(w*ratio)),height:max(1,floor(h*ratio)))
    }

}
