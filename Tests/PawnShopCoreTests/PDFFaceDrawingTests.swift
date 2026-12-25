import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import CoreText
import Foundation
import Testing
@testable import PawnShopCore

/// A PDF pawn drawn from its figure, with its name and the face's own copyright line (#60, #131), on a made PDF: a
/// figure and lines of text, as a pawn box prints them.
@Suite struct PDFFaceDrawingTests {
    let library: PawnLibrary
    let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 0, width: 200, height: 300), rotation: 0)

    init() throws {
        library = try PawnLibrary(folder: temporaryFolder())
    }

    @Test func takesTheCopyrightLineAndNotTheName() throws {
        let pawn = try madePawn(lines: ["OGRE", "© 2013 Somebody, llC"])
        #expect(PawnRenderer(library: library).copyrightLine(of: pawn, side: .front) == "© 2013 SOMEBODY, LLC")
    }

    @Test func takesTheLineFromItsCopyrightSignOn() throws {
        let pawn = try madePawn(lines: ["38 © 2013 Somebody, llC"])
        #expect(PawnRenderer(library: library).copyrightLine(of: pawn, side: .front) == "© 2013 SOMEBODY, LLC")
    }

    @Test func aFaceWithoutACopyrightLineGetsNone() throws {
        let pawn = try madePawn(lines: ["OGRE"])
        #expect(PawnRenderer(library: library).copyrightLine(of: pawn, side: .front) == nil)
    }

    /// Another pawn's line, or one of someone else's, along the foot of the page isn't this face's.
    @Test func leavesALineThatRunsBelowTheFace() throws {
        let pawn = try madePawn(lines: ["OGRE", "", "© 2013 Somebody Else"], faceFoot: 25)
        #expect(PawnRenderer(library: library).copyrightLine(of: pawn, side: .front) == nil)
    }

    /// The made face's words are its only dark pixels below the art, so none there means none were drawn.
    @Test func printsTheNameUnlessTheSheetHidesIt() throws {
        var pawn = try madePawn(lines: ["OGRE"])
        #expect(try darkPixels(of: pawn) > 0)
        pawn.sheetPrintsName = false
        #expect(try darkPixels(of: pawn) == 0)
    }

    /// Such a pawn is called "Unknown Test Box" in the library.
    @Test func aPawnThatNeedsANamePrintsNoneUntilItHasOne() throws {
        var pawn = try madePawn(lines: [])
        pawn.needsName = true
        #expect(try darkPixels(of: pawn) == 0)
        var entry = SheetEntry(pawnID: pawn.id, count: 1)
        #expect(!entry.printsName(of: pawn, on: SheetSettings()))
        entry.setLooks(SheetPawnLooks(name: "Ember", size: .medium, showsName: true), over: pawn, on: SheetSettings())
        #expect(try darkPixels(of: entry.applied(to: pawn, on: SheetSettings())) > 0)
    }

    @Test func keepsTheCopyrightLineWhenTheNameIsHidden() throws {
        var pawn = try madePawn(lines: ["OGRE", "© 2013 Somebody"])
        pawn.sheetPrintsName = false
        #expect(try darkPixels(of: pawn) > 0)
    }

    @Test func aFaceWithoutAFigurePrintsAsItIs() throws {
        var pawn = try madePawn(lines: ["OGRE"], hasArt: false)
        let renderer = PawnRenderer(library: library)
        #expect(!renderer.canHideName(of: pawn))
        let printed = try darkPixels(of: pawn)
        #expect(printed > 0)
        pawn.sheetPrintsName = false
        #expect(try darkPixels(of: pawn) == printed)
        pawn.sheetPrintsName = true
        #expect(try darkPixels(of: pawn) != printed, "The sheet's own name goes over the face")
    }

    @Test func aFigureOrOtherArtCanHideItsName() throws {
        let renderer = PawnRenderer(library: library)
        #expect(renderer.canHideName(of: try madePawn(lines: ["OGRE"])))
        #expect(renderer.canHideName(of: Pawn(name: "Hero", size: .medium,
                                              art: .custom(CustomArt(imageFile: "hero.png")))))
    }

    /// Paizo's art often reaches down behind its label: the name goes over it, and the art stays where it was.
    @Test func theNameNeverMovesTheFigure() throws {
        var pawn = try madePawn(lines: ["OGRE", "© 2013 Somebody"], art: CGRect(x: 20, y: 0, width: 160, height: 280))
        let named = try pixels(of: pawn)
        pawn.sheetPrintsName = false
        let nameless = try pixels(of: pawn)
        let aboveTheFoot = nameless.count * 3 / 4
        #expect(named[..<aboveTheFoot] == nameless[..<aboveTheFoot])
        #expect(nameless[..<aboveTheFoot].contains { $0 < 200 }, "The art shows there")
    }

    @Test(arguments: [
        ("© 2020 Paizo Inc.© 2020 Paizo Inc.", "© 2020 PAIZO INC."),
        ("© © 20212021 Paizo Inc. Paizo Inc.", "© 2021 PAIZO INC."),
        ("© 2020Paizo Inc.© 2020Paizo Inc.", "© 2020 PAIZO INC."),
        ("38 © 2013 Paizo Publishing, llC", "© 2013 PAIZO PUBLISHING, LLC"),
        ("© 2020 Boo Boo", "© 2020 BOO BOO")
    ]) func readsACopyrightLineThePDFDrawsTwiceOnce(found: String, line: String) {
        #expect(CopyrightLine.reading(found) == line)
    }

    /// The art's own picture often reaches past the face; what shows is what the page shows, at the same place.
    @Test func artThatReachesPastTheFaceIsDrawnWhereThePageHasIt() throws {
        let pawn = try madePawn(lines: [], art: CGRect(x: -40, y: -30, width: 280, height: 360))
        #expect(try shareThatDiffers(from: pawn) < 0.01)
    }

    /// A weapon standing on its tip, with its name beside it instead of below.
    @Test func aThinFigureKeepsItsPlace() throws {
        let pawn = try madePawn(lines: [], art: CGRect(x: 90, y: 5, width: 20, height: 290))
        #expect(try shareThatDiffers(from: pawn) < 0.01)
    }

    /// Measured against the same pawn as printed (R2.5c). The made art leaves room to grow.
    @Test(arguments: [1.0, 0.5, 0.1, 1.15, 9.0])
    func aFigureOfAnotherSizeKeepsItsFeetInPlaceAndStaysOnThePawn(scale: Double) throws {
        let pawn = try madePawn(lines: [])
        let largest = try #require(PawnRenderer(library: library).largestFigureScale(of: pawn))
        #expect(largest > 1.15)
        let share = min(max(scale, FigureSize.smallest), largest)
        let printed = try figureRows(of: pawn), sized = try figureRows(of: pawn.showingFigure(at: scale))
        #expect(printed.count > 100, "The figure shows")
        #expect(abs(sized.upperBound - printed.upperBound) <= 2, "Its feet stay: \(sized), printed \(printed)")
        #expect(abs(Double(sized.count) - Double(printed.count) * share) <= 4, "\(sized), printed \(printed)")
    }

    @Test func aFigureThatReachesTheEdgeCanOnlyGetSmaller() throws {
        let pawn = try madePawn(lines: [], art: CGRect(x: -100, y: -110, width: 400, height: 520))
        #expect(PawnRenderer(library: library).largestFigureScale(of: pawn) == FigureSize.asPrinted)
        #expect(try pixels(of: pawn.showingFigure(at: 2), printsName: false) == pixels(of: pawn, printsName: false))
    }

    /// It could grow more than four times, but no more than that is kept, so the slider has to end there.
    @Test func theSliderOfASmallFigureEndsAtTheLargestSizeThatIsKept() throws {
        let pawn = try madePawn(lines: [], art: CGRect(x: 80, y: 20, width: 40, height: 40))
        let largest = try #require(PawnRenderer(library: library).largestFigureScale(of: pawn))
        #expect(largest == FigureSize.largestKept)
        let atTheRight = FigureSize.scale(at: 1, largest: largest)
        #expect(FigureSize.position(of: atTheRight, largest: largest) == 1)
    }

    @Test func onlyAFigureCutFromAPDFCanBeResized() throws {
        let hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
        #expect(PawnRenderer(library: library).largestFigureScale(of: hero) == nil)
        let faceAlone = try madePawn(lines: ["OGRE"], hasArt: false)
        #expect(PawnRenderer(library: library).largestFigureScale(of: faceAlone) == nil)
    }

    @Test(arguments: [1.0, 1.6])
    func theSliderHasTheSizeAsPrintedInTheMiddleWhenThereIsRoom(largest: Double) {
        #expect(FigureSize.position(of: 1, largest: largest) == (largest > 1 ? 0.5 : 1))
        #expect(FigureSize.position(of: 0.5, largest: largest) == 0)
        #expect(FigureSize.position(of: 4, largest: largest) == 1)
        for scale in stride(from: 0.5, through: largest, by: 0.05).map(FigureSize.limited) {
            let position = FigureSize.position(of: scale, largest: largest)
            #expect(FigureSize.scale(at: position, largest: largest) == scale)
        }
    }

    @Test func aLineWithoutACopyrightSignOrAfterItIsNone() {
        #expect(CopyrightLine.reading("OGRE") == nil && CopyrightLine.reading("OGRE ©") == nil)
    }

    /// The rows that show the figure, counted from the top, on a pawn whose name is hidden.
    private func figureRows(of pawn: Pawn) throws -> Range<Int> {
        let pixels = try pixels(of: pawn, printsName: false)
        let rowBytes = pixels.count / 300
        let rows = (0..<300).filter { row in
            stride(from: row * rowBytes, to: (row + 1) * rowBytes, by: 4)
                .contains { min(pixels[$0], pixels[$0 + 1], pixels[$0 + 2]) < 200 }
        }
        return try #require(rows.first)..<(try #require(rows.last) + 1)
    }

    /// The nearly black pixels in the bottom quarter, below the made face's art.
    private func darkPixels(of pawn: Pawn) throws -> Int {
        let pixels = try pixels(of: pawn)
        return stride(from: pixels.count * 3 / 4, to: pixels.count, by: 4).filter { pixels[$0] < 60 }.count
    }

    /// The share of the clean face's color values that clearly differ from the printed page's. Only the smoothed
    /// edges may: the page and the figure are drawn in another way.
    private func shareThatDiffers(from pawn: Pawn) throws -> Double {
        let (clean, printed) = (try pixels(of: pawn, printsName: false), try printedPixels(of: pawn))
        try #require(clean.count == printed.count && printed.contains { $0 < 200 })
        let differing = zip(clean, printed).filter { abs(Int($0) - Int($1)) > 32 }.count
        return Double(differing) / Double(clean.count)
    }

    private func pixels(of pawn: Pawn, printsName: Bool) throws -> [UInt8] {
        var pawn = pawn
        pawn.sheetPrintsName = printsName
        return try pixels(of: pawn)
    }

    /// The page itself, as the renderer draws a face that has no figure.
    private func printedPixels(of pawn: Pawn) throws -> [UInt8] {
        let renderer = PawnRenderer(library: library)
        return try pixels(of: try #require(renderer.bitmap(of: pawn, height: 300) { context, rect in
            renderer.drawPDFFace(face, sourceID: "made", in: rect, context: context)
        }))
    }

    /// The pawn's front, 300 pixels tall, as red, green, blue and alpha from the top row down.
    private func pixels(of pawn: Pawn) throws -> [UInt8] {
        try pixels(of: try #require(PawnRenderer(library: library).thumbnail(of: pawn, height: 300)))
    }

    private func pixels(of image: CGImage) throws -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try #require(CGContext(data: &pixels, width: image.width, height: image.height,
                                             bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return pixels
    }

    private func madePawn(lines: [String], hasArt: Bool = true, faceFoot: CGFloat = 0,
                          art: CGRect = CGRect(x: 20, y: 80, width: 160, height: 200)) throws -> Pawn {
        let url = library.folders.sourceFile(id: "made")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try madePDF(lines: lines, art: hasArt ? art : nil).write(to: url)
        let rect = CGRect(x: 0, y: faceFoot, width: face.rect.width, height: face.rect.height - faceFoot)
        let cut = PawnFace(pageIndex: 0, rect: rect, rotation: 0)
        return Pawn(name: "Goblin Boss", size: .medium, art: .pdf(sourceID: "made", front: cut, back: cut))
    }

    private func madePDF(lines: [String], art: CGRect?) -> Data {
        let data = NSMutableData()
        var box = face.rect
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        context.beginPDFPage(nil)
        if let art { context.draw(creatureArt(), in: art) }
        let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
        for (index, text) in lines.enumerated() {
            context.textPosition = CGPoint(x: 20, y: 50 - CGFloat(index) * 20)
            CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font])),
                       context)
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }
}
