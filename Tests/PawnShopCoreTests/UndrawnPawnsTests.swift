import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
import Testing
@testable import PawnShopCore

/// Which pawns an exported or printed sheet names as not drawn.
@Suite struct UndrawnPawnsTests {
    static let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 0, width: 72, height: 120), rotation: 0)
    let library: PawnLibrary

    init() throws {
        library = try PawnLibrary(folder: temporaryFolder())
    }

    @Test(arguments: [
        PawnArt.custom(CustomArt(imageFile: "gone.png")),
        .token(TokenArt(sourceID: "tokens", frontPicture: "gone.png")),
        .picture(PictureArt(sourceID: "gone", picture: "gone.heic")),
        .pdf(sourceID: "gone", front: face, back: face)
    ])
    func aPawnWithoutItsArtIsNamedOnce(art: PawnArt) {
        let undrawn = undrawn(Pawn(name: "Imp", size: .medium, art: art), copies: 5)
        #expect(undrawn.names == ["Imp"])
    }

    @Test func aPawnTheLibraryLacksIsNamedAsTheSheetKnowsIt() {
        var labeled = SheetEntry(pawnID: UUID(), count: 2)
        labeled.label = ArtReference(id: labeled.pawnID!, name: "Ogre", product: "Monster Box")
        var renamed = SheetEntry(pawnID: UUID(), count: 1)
        renamed.name = "Grog"
        let sheet = PawnSheet(entries: [labeled, renamed, SheetEntry(pawnID: UUID(), count: 1)])
        #expect(Set(exporter(sheet).pdf().undrawn.names) == ["Ogre", "Grog", "Missing pawn"])
    }

    @Test func aPawnWithItsArtIsNotNamed() throws {
        let canvas = Canvas(size: CGSize(width: 200, height: 400))
        writePNG(try #require(canvas.context.makeImage()), to: library.customFolder.appendingPathComponent("hero.png"))
        let hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
        #expect(undrawn(hero, copies: 1).isEmpty)
    }

    /// What little memory does: there is no bitmap to draw the face in.
    @Test func aFaceWithoutABitmapIsNamed() {
        let flatArt = FlatArt()
        let canvas = Canvas(size: CGSize(width: 10, height: 10))
        let pawn = Pawn(name: "Imp", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
        flatArt.drawFace(FlatArt.Face(pawn: pawn, side: .front), in: .zero, context: canvas.context) { _ in }
        #expect(flatArt.undrawn.names == ["Imp"])
    }

    @Test(arguments: [
        (1, "1 pawn can't be drawn: P1. It comes out blank or gray."),
        (2, "2 pawns can't be drawn: P1 and P2. They come out blank or gray."),
        (3, "3 pawns can't be drawn: P1, P2, and P3. They come out blank or gray."),
        (8, "8 pawns can't be drawn: P1, P2, P3, and 5 more. They come out blank or gray.")
    ])
    func theQuestionNamesTheFirstFew(count: Int, explanation: String) {
        var undrawn = UndrawnPawns()
        (1...count).forEach { undrawn.add("P\($0)", id: UUID()) }
        #expect(undrawn.explanation == explanation)
    }

    private func undrawn(_ pawn: Pawn, copies: Int) -> UndrawnPawns {
        var sheet = PawnSheet()
        sheet.add(pawn.id, copies: copies)
        return exporter(sheet).pdf { page in page.map { _ in .pawn(.found(pawn)) } }.undrawn
    }

    private func exporter(_ sheet: PawnSheet) -> SheetExporter {
        SheetExporter(sheet: sheet, library: library, renderer: PawnRenderer(library: library))
    }
}
