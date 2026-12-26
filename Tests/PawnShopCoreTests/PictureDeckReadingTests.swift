import ArtExtraction
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
import ArtExtractionTestSupport
@testable import PawnShopCore

/// The tests that read a deck sold as pictures, one at a time. Each holds a concurrency thread inside Vision's
/// synchronous read for as long as it takes, about 20 s on GitHub's 3-core Macs: three at once took every thread
/// there and nothing could finish (pawn-shop#123). They use the other suites' folders and helpers.
@Suite(.serialized) struct PictureDeckReadingTests {
    let deckImport = ItemDeckImportTests()
    let readingAgain = ReadingAgainTests()

    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func writesTheItemsOfADeckSoldAsPicturesAndKeepsNoCopyOfTheFolder() throws {
        let deck = try deckImport.product("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        #expect(PawnLibrary.isImportable(deck.appendingPathComponent("Deck Backs1.jpg")))
        #expect(PawnLibrary.importableFiles([deck.appendingPathComponent("Deck Backs1.jpg")])
                .map { $0.resolvingSymlinksInPath().path } == [deck.resolvingSymlinksInPath().path])
        let library = try PawnLibrary(folder: deckImport.libraryFolder)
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

    /// Text recognition can come back empty (a card it can't read, or a machine without it): the import says so, and
    /// the deck isn't recorded as read, so it can be added again (tabletop-kit#168).
    @Test func aDeckSoldAsPicturesWhoseNamesCantBeReadAddsNothing() throws {
        let deck = try deckImport.product("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        for index in 1...3 { try writeBlankJPEG(to: deck.appendingPathComponent("Deck Fronts\(index).jpg")) }
        let library = try PawnLibrary(folder: deckImport.libraryFolder)
        #expect(throws: PawnExtractionError.namesUnreadable("Pathfinder Weapons & Armor Deck")) {
            try library.importPDF(at: deck)
        }
        #expect(library.itemArt.isEmpty && library.pawns.isEmpty && !library.hasImported(deck))
    }

    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func countsTheItemsWhoseNamesCantBeRead() throws {
        let deck = try deckImport.product("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        try writeBlankJPEG(to: deck.appendingPathComponent("Deck Fronts2.jpg"))
        let library = try PawnLibrary(folder: deckImport.libraryFolder)
        let report = try library.importPDF(at: deck)
        #expect(report.unnamedItems == 1 && report.itemArtAdded == 2 && library.itemArt.count == 2)
    }

    /// Image decks have a reader version of their own (pawn-shop#61): a deck the PDF reader read is read again.
    @Test(.enabled(if: textRecognitionWorks, "text recognition doesn't work on this machine"))
    func readsAgainAnImageDeckReadByThePDFReader() throws {
        let deck = readingAgain.folder.appendingPathComponent("Pathfinder Weapons & Armor Deck")
        try writeImageDeck(["DAGGER", "LONGSWORD", "WHIP"], in: deck)
        try readingAgain.library().importPDF(at: deck)
        #expect(try readingAgain.library().sources.map(\.readerVersion) == [PawnExtractor.imageDeckVersion])
        #expect(try !readingAgain.library().hasFilesToReadAgain)

        let library = try readingAgain.libraryReadByAnOlderReader(version: PawnExtractor.version)
        #expect(!library.hasImported(deck))
        #expect(library.filesToReadAgain.map { $0.resolvingSymlinksInPath().path }
                == [deck.resolvingSymlinksInPath().path])
        try readingAgain.readAgain(library)
        #expect(library.sources.map(\.readerVersion) == [PawnExtractor.imageDeckVersion])
        #expect(library.itemArt.count == 3 && library.hasImported(deck) && !library.hasFilesToReadAgain)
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
