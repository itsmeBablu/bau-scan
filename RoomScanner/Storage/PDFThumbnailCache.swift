import Foundation
import CoreGraphics

/// First-page previews are bounded and decoded away from the main actor.
actor PDFThumbnailCache {
    static let shared = PDFThumbnailCache()
    private let cache = NSCache<NSString,CGImage>()
    init() { cache.countLimit = 32; cache.totalCostLimit = 16*1_048_576 }

    func image(_ url:URL,maximumPixelSize:Int = 600) throws -> CGImage {
        try Task.checkCancellation()
        guard (1...1200).contains(maximumPixelSize) else { throw CocoaError(.fileReadTooLarge) }
        let file = try SafePackageRead.fileURL(url,root:url.deletingLastPathComponent())
        let revision = try SavedFileRevision(file)
        guard revision.bytes <= 100*1_048_576 else { throw CocoaError(.fileReadTooLarge) }
        let key = "\(revision.path)|\(revision.fileID)|\(revision.modified?.timeIntervalSince1970 ?? 0)|\(revision.bytes)|\(maximumPixelSize)" as NSString
        if let image = cache.object(forKey:key) { return image }
        guard let document = CGPDFDocument(file as CFURL),!document.isEncrypted,
              let page = document.page(at:1) else { throw CocoaError(.fileReadCorruptFile) }
        let box = page.getBoxRect(.mediaBox)
        guard box.width.isFinite,box.height.isFinite,box.width > 0,box.height > 0 else { throw CocoaError(.fileReadCorruptFile) }
        let quarterTurn = abs(page.rotationAngle)%180 == 90
        let pageWidth = quarterTurn ? box.height : box.width,pageHeight = quarterTurn ? box.width : box.height
        let ratio = CGFloat(maximumPixelSize)/max(pageWidth,pageHeight)
        let width = max(1,Int((pageWidth*ratio).rounded())),height = max(1,Int((pageHeight*ratio).rounded()))
        guard let context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw CocoaError(.fileReadTooLarge) }
        let rect = CGRect(x:0,y:0,width:width,height:height)
        context.setFillColor(CGColor(gray:1,alpha:1)); context.fill(rect)
        context.concatenate(page.getDrawingTransform(.mediaBox,rect:rect,rotate:0,preserveAspectRatio:true))
        context.drawPDFPage(page)
        try Task.checkCancellation()
        guard try SavedFileRevision(file) == revision else { throw CocoaError(.fileReadUnknown) }
        guard let image = context.makeImage() else { throw CocoaError(.fileReadCorruptFile) }
        cache.setObject(image,forKey:key,cost:image.bytesPerRow*image.height)
        return image
    }
}
