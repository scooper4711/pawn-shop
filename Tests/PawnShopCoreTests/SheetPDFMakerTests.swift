import ArtExtractionTestSupport
import CoreGraphics
import Foundation
import PDFKit
import Synchronization
import Testing
@testable import PawnShopCore

/// A sheet made into a PDF off the main thread.
@Suite struct SheetPDFMakerTests {
    let library: PawnLibrary
    let hero: Pawn

    init() throws {
        library = try PawnLibrary(folder: temporaryFolder())
        let canvas = Canvas(size: CGSize(width: 200, height: 400))
        writePNG(try #require(canvas.context.makeImage()), to: library.customFolder.appendingPathComponent("hero.png"))
        hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
    }

    @Test func makesEveryPageAndTellsOfEach() async throws {
        let drawing = drawing(of: hero, copies: 60)
        let pages = Told()
        let made = await SheetPDFMaker(folders: library.folders).pdf(of: drawing) { pages.add($0) }
        let pdf = try #require(made)
        let count = try #require(PDFDocument(data: pdf.data)?.pageCount)
        #expect(count > 1 && count == drawing.pageCount)
        #expect(pages.all == Array(1...count))
        #expect(pdf.undrawn.isEmpty)
    }

    @Test func namesTheUndrawnPawns() async throws {
        var imp = hero
        imp.name = "Imp"
        imp.art = .custom(CustomArt(imageFile: "gone.png"))
        let made = await SheetPDFMaker(folders: library.folders).pdf(of: drawing(of: imp, copies: 3))
        #expect(made?.undrawn.names == ["Imp"])
    }

    /// Cancelled at the second page: nothing comes back, and nothing is left in the folders it could write to.
    @Test func cancelingLeavesNothingBehind() async throws {
        let before = try files()
        let drawing = drawing(of: hero, copies: 60)
        let maker = SheetPDFMaker(folders: library.folders)
        let pages = Told()
        let task = Mutex<Task<ExportedSheet?, Never>?>(nil)
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let making = Task {
            for await _ in started { break }
            return await maker.pdf(of: drawing) { page in
                pages.add(page)
                if page == 2 { task.withLock { $0?.cancel() } }
            }
        }
        task.withLock { $0 = making }
        start.finish()
        #expect(await making.value == nil)
        #expect(pages.all == [1, 2])
        #expect(try files() == before)
    }

    @Test func setsTheCardSettingsOnItsRenderer() async {
        let told = Told()
        let maker = SheetPDFMaker(folders: library.folders) { _ in told.add(0) }
        _ = await maker.pdf(of: drawing(of: hero, copies: 1))
        #expect(told.all == [0])
    }

    private func drawing(of pawn: Pawn, copies: Int) -> SheetDrawing {
        var sheet = PawnSheet()
        sheet.add(pawn.id, copies: copies)
        let exporter = SheetExporter(sheet: sheet, library: library, renderer: PawnRenderer(library: library))
        return exporter.drawing { page in page.map { _ in .pawn(.found(pawn)) } }
    }

    private func files() throws -> [String] {
        let found = FileManager.default.enumerator(atPath: library.folders.custom.deletingLastPathComponent().path)
        return (found?.allObjects as? [String] ?? []).sorted()
    }

    /// Numbers told from another thread.
    private final class Told: Sendable {
        private let numbers = Mutex<[Int]>([])
        var all: [Int] { numbers.withLock { $0 } }

        func add(_ number: Int) { numbers.withLock { $0.append(number) } }
    }
}
