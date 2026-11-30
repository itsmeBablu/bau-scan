import XCTest
import CoreGraphics
@testable import RoomScanner

final class PDFThumbnailCacheTests:XCTestCase {
    private func pdf(at url:URL,firstPageWhite:Bool) throws {
        var bounds = CGRect(x:0,y:0,width:200,height:400)
        let context = try XCTUnwrap(CGContext(url as CFURL,mediaBox:&bounds,nil))
        for white in [firstPageWhite,!firstPageWhite] {
            context.beginPDFPage(nil)
            context.setFillColor(CGColor(gray:white ? 1 : 0,alpha:1))
            context.fill(bounds); context.endPDFPage()
        }
        context.closePDF()
    }
    func testRendersFirstPageAtBoundedSizeWithoutChangingPDF() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let file = root.appendingPathComponent("report.pdf")
        try pdf(at:file,firstPageWhite:false)
        let before = try Data(contentsOf:file)
        let image = try await PDFThumbnailCache().image(file,maximumPixelSize:300)
        XCTAssertEqual(image.width,150); XCTAssertEqual(image.height,300)
        let pixels = try XCTUnwrap(image.dataProvider?.data) as Data
        let middle = (image.height/2)*image.bytesPerRow+(image.width/2)*4
        XCTAssertEqual(Array(pixels[middle..<middle+3]),[0,0,0],"The second PDF page is white; preview must use page one")
        XCTAssertEqual(try Data(contentsOf:file),before)
    }
    func testReplacementRefreshesPreviewRatherThanReturningCachedPage() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let file = root.appendingPathComponent("report.pdf"),replacement = root.appendingPathComponent("replacement.pdf")
        let cache = PDFThumbnailCache()
        try pdf(at:file,firstPageWhite:false)
        let first = try await cache.image(file,maximumPixelSize:200)
        try pdf(at:replacement,firstPageWhite:true)
        try Data(contentsOf:replacement).write(to:file,options:.atomic)
        let next = try await cache.image(file,maximumPixelSize:200)
        XCTAssertNotEqual(first.dataProvider?.data,next.dataProvider?.data)
    }
    func testCorruptPDFIsRejected() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".pdf")
        defer { try? FileManager.default.removeItem(at:file) }
        try Data("not a PDF".utf8).write(to:file)
        do { _ = try await PDFThumbnailCache().image(file); XCTFail("Corrupt PDFs must not render") }
        catch { XCTAssertNotNil(error as NSError) }
    }
}
