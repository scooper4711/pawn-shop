import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Testing
@testable import PawnShopCore

/// An exported sheet holds only what its pages show, looked up in the finished PDF: a clip hides the rest on
/// screen and on paper, but leaves it in the file.
@Suite struct ExportedSheetContentsTests {
    static let line = "A. Player, player@example.com"
    let library: PawnLibrary

    init() throws {
        library = try PawnLibrary(folder: temporaryFolder())
    }

    @Test(arguments: [nil, true, false]) func aPDFPawnBringsNothingElseFromItsPage(printsName: Bool?) throws {
        let pawn = try goblin()
        let contents = exported(pawn, printsName: printsName)
        #expect(contents.count(of: "red") > 0)
        #expect(contents.count(of: "blue") == 0)
        #expect(contents.images.count == 1)
        #expect(contents.forms == 0)
        #expect(contents.fonts == (printsName == false ? 0 : 1))
        #expect(contents.details.isDisjoint(with: ["Title", "Author", "Subject", "Keywords"]))
        #expect(!contents.holds(Self.line))
    }

    @Test func aSheetWithoutNamesHoldsNoFont() throws {
        let pawn = try goblin()
        var settings = SheetSettings()
        settings.printsNames = false
        let printed = SheetEntry(pawnID: pawn.id, count: 1).applied(to: pawn, on: settings)
        let contents = exported(.pawn(.found(printed)), copies: 1)
        #expect(contents.count(of: "red") > 0 && contents.fonts == 0)
    }

    /// Red above and blue below, zoomed in on the red.
    @Test func aZoomedPictureBringsOnlyThePartThatShows() throws {
        try writePhoto(halves(), to: library.customFolder.appendingPathComponent("hero.jpg"))
        let art = CustomArt(imageFile: "hero.jpg", focus: CGPoint(x: 0.5, y: 1), showsName: false,
                            scale: ArtFraming.maximumScale)
        let contents = exported(Pawn(name: "Hero", size: .medium, art: .custom(art)))
        #expect(contents.count(of: "red") > 0)
        #expect(contents.count(of: "blue") == 0)
        #expect(!contents.holds(Self.line), "The photo's own details stay behind")
        #expect(!contents.hasPictureWithLocation)
    }

    /// A blue square with a red disc in it: the corners outside the token are cut off.
    @Test func aRoundTokenBringsNoCorners() throws {
        try FileManager.default.createDirectory(at: library.folders.tokens, withIntermediateDirectories: true)
        writePNG(picture(blue: CGRect(x: 0, y: 0, width: 400, height: 400), redDisc: true),
                 to: library.folders.tokens.appendingPathComponent("token.png"))
        let art = TokenArt(sourceID: "tokens", frontPicture: "token.png")
        let contents = exported(Pawn(name: "Imp", size: .medium, art: .token(art)), printsName: false)
        #expect(contents.count(of: "red") > 0)
        #expect(contents.count(of: "blue") == 0)
    }

    @Test func aPawnPrintedFiveTimesIsInTheFileOnce() throws {
        writePNG(picture(blue: CGRect(x: 0, y: 0, width: 200, height: 400), redDisc: false),
                 to: library.customFolder.appendingPathComponent("hero.png"))
        let hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
        #expect(exported(hero, copies: 5).images.count == 2, "A front and a mirrored back")
    }

    @Test func anItemCardBringsItsPictureWithoutThePicturesDetails() throws {
        try writePhoto(halves(), to: library.folders.items.appendingPathComponent("potion.jpg"))
        let art = ItemArtwork(name: "Potion", sourceID: "deck", picture: .drawn(file: "potion.jpg"),
                              fingerprint: ArtFingerprint(imageDigests: []))
        let card = ItemCardContent(item: catalogItem("Potion", level: 1), artwork: art)
        let contents = exported(.card(card), copies: 1)
        #expect(contents.count(of: "red") > 0)
        #expect(!contents.holds(Self.line))
        #expect(!contents.hasPictureWithLocation)
    }

    // MARK: Helpers

    /// The pawn with red art on the made page.
    private func goblin() throws -> Pawn {
        let url = library.folders.sourceFile(id: "made")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try twoPawnPage().write(to: url)
        let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 100, width: 72, height: 120), rotation: 0)
        return Pawn(name: "Goblin", size: .medium, art: .pdf(sourceID: "made", front: face, back: face))
    }

    private func exported(_ pawn: Pawn, copies: Int = 1, printsName: Bool? = nil) -> PDFContents {
        var printed = pawn
        printed.sheetPrintsName = printsName
        return exported(.pawn(.found(printed)), copies: copies)
    }

    /// A sheet of medium strips that all show `content`.
    private func exported(_ content: PlacedContent, copies: Int) -> PDFContents {
        var sheet = PawnSheet()
        sheet.add(UUID(), copies: copies)
        let renderer = PawnRenderer(library: library)
        renderer.printsCardBackgrounds = false
        let exporter = SheetExporter(sheet: sheet, library: library, renderer: renderer)
        return PDFContents(exporter.pdf { page in page.map { _ in content } }.data)
    }

    /// A pawn with red art, its neighbor with blue art, and a line at the page's foot.
    private func twoPawnPage() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 200, height: 260)
        let context = CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &box,
                                [kCGPDFContextTitle: Self.line, kCGPDFContextAuthor: Self.line] as CFDictionary)!
        context.beginPDFPage(nil)
        context.draw(plain(red: 1, blue: 0), in: CGRect(x: 6, y: 130, width: 60, height: 80))
        context.draw(plain(red: 0, blue: 1), in: CGRect(x: 106, y: 130, width: 60, height: 80))
        let font = CTFontCreateWithName("Helvetica" as CFString, 9, nil)
        for (text, origin) in [("GOBLIN", CGPoint(x: 12, y: 110)), ("IMP", CGPoint(x: 112, y: 110)),
                               (Self.line, CGPoint(x: 20, y: 20))] {
            context.textPosition = origin
            CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font])),
                       context)
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    private func plain(red: CGFloat, blue: CGFloat) -> CGImage {
        let canvas = Canvas(size: CGSize(width: 60, height: 80))
        canvas.context.setFillColor(red: red, green: 0, blue: blue, alpha: 1)
        canvas.context.fill(CGRect(x: 0, y: 0, width: 60, height: 80))
        return canvas.context.makeImage()!
    }

    private func halves() -> CGImage {
        picture(blue: CGRect(x: 0, y: 0, width: 400, height: 200), redDisc: false)
    }

    private func picture(blue: CGRect, redDisc: Bool) -> CGImage {
        let canvas = Canvas(size: CGSize(width: 400, height: 400))
        let (whole, context) = (CGRect(x: 0, y: 0, width: 400, height: 400), canvas.context)
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(whole)
        context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
        context.fill(blue)
        if redDisc {
            context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            // A little past the token's edge, so its smoothed rim has no blue.
            context.fillEllipse(in: whole.insetBy(dx: -8, dy: -8))
        }
        return context.makeImage()!
    }

    /// A photo with details of its own, as a camera writes them.
    private func writePhoto(_ image: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil))
        let details = [kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: Self.line],
                       kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFArtist: Self.line],
                       kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 12.5,
                                                       kCGImagePropertyGPSLatitudeRef: "N"]] as CFDictionary
        CGImageDestinationAddImage(destination, image, details)
        #expect(CGImageDestinationFinalize(destination))
    }
}
