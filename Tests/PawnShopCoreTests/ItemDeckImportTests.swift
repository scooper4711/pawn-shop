import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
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

    @Test(.enabled(if: textRecognitionWorks, "Reads the cards' names, which needs Vision text recognition"))
    func writesTheItemsOfADeckSoldAsPicturesAndKeepsNoCopyOfTheFolder() throws {
        let deck = try product("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        #expect(PawnLibrary.isImportable(deck.appendingPathComponent("Deck Backs1.jpg")))
        #expect(PawnLibrary.importableFiles([deck.appendingPathComponent("Deck Backs1.jpg")])
                .map { $0.resolvingSymlinksInPath().path } == [deck.resolvingSymlinksInPath().path])
        let library = try PawnLibrary(folder: libraryFolder)
        let report = try library.importPDF(at: deck)
        #expect(report.itemArtAdded == 3 && library.pawns.isEmpty)
        #expect(library.hasImported(deck.appendingPathComponent("Deck Fronts2.jpg")))
        for artwork in library.itemArt {
            guard case .drawn(let file) = artwork.picture else { Issue.record("expected a drawn item"); continue }
            #expect(FileManager.default.fileExists(atPath: library.folders.items.appendingPathComponent(file).path))
        }
        let source = try #require(library.sources.first)
        #expect(!FileManager.default.fileExists(atPath: library.fileURL(forSource: source.id).path))
    }

    /// Text recognition can come back empty (a card it can't read, or a machine without it): nothing is added. This
    /// is today's behavior, an import that adds nothing and says nothing, which tabletop-kit#168 may change.
    @Test func aDeckSoldAsPicturesWhoseNamesCantBeReadAddsNothing() throws {
        let deck = try product("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        for index in 1...3 { try writeBlankJPEG(to: deck.appendingPathComponent("Deck Fronts\(index).jpg")) }
        let library = try PawnLibrary(folder: libraryFolder)
        let report = try library.importPDF(at: deck)
        #expect(report.itemArtAdded == 0 && library.itemArt.isEmpty && library.pawns.isEmpty)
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

    private func product(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A card front with nothing on it to read.
    private func writeBlankJPEG(to url: URL) throws {
        let context = try #require(CGContext(data: nil, width: pictureCardSize.width, height: pictureCardSize.height,
                                             bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: pictureCardSize.width, height: pictureCardSize.height))
        let image = try #require(context.makeImage())
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL,
                                                                        UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
    }
}
