import Foundation
import Testing
import ArtExtractionTestSupport
@testable import PawnShopCore

/// Item decks give items' art for their cards, not pawns.
@Suite struct ItemDeckImportTests {
    let folder = temporaryFolder()
    var libraryFolder: URL { folder.appendingPathComponent("Library") }

    @Test func keepsAPDFDecksItemArtApartFromThePawns() throws {
        let deck = try writeCardDeck(threeItems, named: "PZO2230 Guns Deck.pdf",
                                     in: try product("Pathfinder Guns Deck"))
        let library = try PawnLibrary(folder: libraryFolder)
        let report = try library.importPDF(at: deck)
        #expect(library.pawns.isEmpty && report.added == 0)
        #expect(report.itemArtAdded == 3 && library.itemArt.map(\.name).contains("Healing Potion"))
        #expect(library.itemArt.allSatisfy { if case .figure = $0.picture { true } else { false } })
        let source = try #require(library.sources.first)
        #expect(FileManager.default.fileExists(atPath: library.fileURL(forSource: source.id).path))
    }

    @Test func importingADeckAgainAddsNoArt() throws {
        let deck = try writeCardDeck(threeItems, named: "Guns Deck.pdf", in: try product("Pathfinder Guns Deck"))
        let library = try PawnLibrary(folder: libraryFolder)
        try library.importPDF(at: deck)
        let again = try library.importPDF(at: deck)
        #expect(again.wasImported && library.itemArt.count == 3)
        let reopened = try PawnLibrary(folder: libraryFolder)
        #expect(reopened.itemArt == library.itemArt)
    }

    func product(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
