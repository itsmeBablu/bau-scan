import Foundation
import CoreGraphics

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
            context.beginPDFPage(nil);renderer.draw(house,in:context,size:size);context.endPDFPage()
        }
        context.closePDF();return data as Data
    }
    static func previewPNG(_ revision:ProjectLayoutRevision,floorID:UUID,projectName:String,preset:ProjectSheetPreset,locale:Locale,unit:MeasurementUnit) throws -> Data {
        guard let floor = revision.floors.first(where:{$0.id == floorID}) else { throw CocoaError(.fileReadCorruptFile) }
        var sheet = revision;sheet.floors = [floor];sheet.stairLinks = nil
        let data = try pdf(sheet,projectName:projectName,preset:preset,locale:locale,unit:unit)
        guard let provider = CGDataProvider(data:data as CFData),let document = CGPDFDocument(provider),let page = document.page(at:1) else { throw CocoaError(.fileReadCorruptFile) }
        let ratio = min(1,1200/max(preset.widthPoints,preset.heightPoints))
        let width = max(1,Int(preset.widthPoints*ratio)),height = max(1,Int(preset.heightPoints*ratio))
        guard let context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadTooLarge) }
        context.concatenate(page.getDrawingTransform(.mediaBox,rect:CGRect(x:0,y:0,width:width,height:height),rotate:0,preserveAspectRatio:true))
        context.drawPDFPage(page)
        guard let image = context.makeImage(),let png = PlanRenderer.encodePNG(image) else { throw CocoaError(.fileReadCorruptFile) }
        return png
    }

}
