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
    static func pdf(_ revision:ProjectLayoutRevision,projectName:String,preset:ProjectSheetPreset = .init(),locale:Locale,unit:MeasurementUnit) throws -> Data {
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
        }
        context.closePDF();return data as Data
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

    static func previewPNG(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit) throws -> Data {
        try png(revision,floorID:floorID,projectName:projectName,preset:preset,locale:locale,unit:unit,pixelScale:min(1,1200/max(preset.widthPoints,preset.heightPoints)))
    }
    /// Full sheet PNG and preview both rasterize the actual vector sheet. This
    /// preserves floor names, accepted annotations, north/alignment and scale.
    static func png(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit,pixelScale:Double = 4) throws -> Data {
        guard let floor = revision.floors.first(where:{$0.id == floorID}) else { throw CocoaError(.fileReadCorruptFile) }
        var sheet = revision;sheet.floors = [floor];sheet.stairLinks = nil
        let data = try pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit)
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
