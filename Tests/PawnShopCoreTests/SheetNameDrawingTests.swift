import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import CoreText
import Foundation
import Testing
@testable import PawnShopCore

/// A renamed PDF pawn drawn from its raw figure, with the face's own copyright line (#131), on a made PDF: a
/// figure and lines of text, as a pawn box prints them.
@Suite struct SheetNameDrawingTests {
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

    @Test func drawsTheFigureOfAFaceThatHasOne() throws {
        let pawn = try madePawn(lines: ["OGRE", "© 2013 Somebody, llC"])
        let context = try #require(CGContext(data: nil, width: 100, height: 150, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let renderer = PawnRenderer(library: library)
        #expect(renderer.drawFigure(of: face, sourceID: "made", in: CGRect(x: 0, y: 0, width: 100, height: 150),
                                    context: context))
        #expect(renderer.thumbnail(of: pawn, height: 150) != nil)
    }

    private func madePawn(lines: [String]) throws -> Pawn {
        let url = library.folders.sourceFile(id: "made")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try madePDF(lines: lines).write(to: url)
        var pawn = Pawn(name: "Goblin Boss", size: .medium, art: .pdf(sourceID: "made", front: face, back: face))
        pawn.sheetPrintsName = true
        return pawn
    }

    private func madePDF(lines: [String]) -> Data {
        let data = NSMutableData()
        var box = face.rect
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        context.beginPDFPage(nil)
        context.draw(creatureArt(), in: CGRect(x: 20, y: 80, width: 160, height: 200))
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
