import CoreGraphics
import Foundation
import Testing
@testable import SheetPreviewFile

@Suite struct SheetPreviewsTests {
    @Test func readsThePicturesBesideTheSheetsKeys() throws {
        let page = try jpeg()
        let json = #"{"entries":[],"previewPages":["\#(page.base64EncodedString())"]}"#
        #expect(SheetPreviews(fileData: Data(json.utf8)).pages == [page])
    }

    @Test func aFileWithoutPicturesHasNone() {
        #expect(SheetPreviews(fileData: Data(#"{"entries":[]}"#.utf8)).pages.isEmpty)
    }

    @Test func unreadablePicturesCountAsNone() {
        #expect(SheetPreviews(fileData: Data(#"{"previewPages":["not base64!"]}"#.utf8)).pages.isEmpty)
        #expect(SheetPreviews(fileData: Data("not json".utf8)).pages.isEmpty)
    }

    @Test func keepsAtMostTheMaximumPages() {
        let pages = Array(repeating: Data([1]), count: SheetPreviews.maximumPages + 5)
        #expect(SheetPreviews(pages: pages).pages.count == SheetPreviews.maximumPages)
    }

    @Test func noPicturesWriteNoKey() throws {
        let json = try JSONEncoder().encode(SheetPreviews())
        #expect(String(bytes: json, encoding: .utf8) == "{}")
    }

    @Test func theFirstPageIsTheThumbnail() throws {
        let previews = SheetPreviews(pages: [try jpeg(width: 40), try jpeg(width: 20)])
        #expect(previews.firstPageImage?.width == 40)
    }

    @Test func aThumbnailKeepsThePagesProportions() {
        let page = CGSize(width: 612, height: 792)
        #expect(SheetPreviews.size(of: page, fitting: CGSize(width: 306, height: 1000))
            == CGSize(width: 306, height: 396))
        #expect(SheetPreviews.size(of: page, fitting: CGSize(width: 1000, height: 396))
            == CGSize(width: 306, height: 396))
    }

    @Test func anEmptyPictureHasNoThumbnailSize() {
        #expect(SheetPreviews.size(of: .zero, fitting: CGSize(width: 64, height: 64)) == .zero)
    }

    @Test(arguments: [1, 2, 3], [false, true])
    func aThumbnailFillsTheCanvasAtEveryScale(scale: Int, hasScaledCoordinates: Bool) throws {
        let page = try #require(SheetPreviews(pages: [try jpeg()]).firstPageImage)
        let canvas = try canvas(width: 30 * scale, height: 40 * scale)
        if hasScaledCoordinates { canvas.scaleBy(x: CGFloat(scale), y: CGFloat(scale)) }
        SheetPreviews.draw(page, filling: canvas)
        let pixels = try #require(canvas.data).assumingMemoryBound(to: UInt8.self)
        for row in [0, canvas.height - 1] {
            for column in [0, canvas.width - 1] {
                #expect(pixels[row * canvas.bytesPerRow + column * 4 + 3] == 255, "row \(row), column \(column)")
            }
        }
    }

    @Test func thePDFHasAPagePerPicture() throws {
        let previews = SheetPreviews(pages: [try jpeg(), try jpeg()])
        let provider = try #require(CGDataProvider(data: previews.pdfData() as CFData))
        #expect(CGPDFDocument(provider)?.numberOfPages == 2)
    }

    @Test func noReadablePictureMakesNoPDF() {
        #expect(SheetPreviews(pages: [Data([1, 2, 3])]).pdfData().isEmpty)
        #expect(SheetPreviews(pages: [Data([1, 2, 3])]).firstPageImage == nil)
    }

    private func jpeg(width: Int = 30) throws -> Data {
        let context = try canvas(width: width, height: 40)
        context.setFillColor(red: 0.8, green: 0.2, blue: 0.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: 40))
        let data = SheetPreviews.jpegData(of: try #require(context.makeImage()))
        #expect(!data.isEmpty)
        return data
    }

    private func canvas(width: Int, height: Int) throws -> CGContext {
        try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    }
}
