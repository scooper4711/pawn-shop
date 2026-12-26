import ArtExtraction
import ArtExtractionTestSupport
import CoreGraphics
import Foundation
import SharedLibraries
import Testing
@testable import PawnShopCore

/// Importing in two steps, the pawns first and their pictures off the main thread (#185).
@Suite struct ImportPictureDrawerTests {
    let folder = temporaryFolder()

    private func library(_ name: String = "Library") throws -> PawnLibrary {
        try PawnLibrary.local(folder: folder.appendingPathComponent(name))
    }

    /// The same file each time it is asked for: written again, a PDF gets another ID and is another product.
    private func box() throws -> URL {
        let name = "Pathfinder Test Pawn Box.pdf"
        let written = folder.appendingPathComponent(name)
        guard !FileManager.default.fileExists(atPath: written.path) else { return written }
        let pawns = [("GOBLIN WARRIOR", 20), ("OWLBEAR", 300)].enumerated().map { index, pawn in
            DrawnPawn(rect: CGRect(x: pawn.1, y: 600, width: 81, height: 138), art: artImage(variant: index),
                      name: pawn.0)
        }
        return try writePawnPDF(pawns, named: name, in: folder)
    }

    private func record(in library: PawnLibrary) throws -> RecordedImport {
        try library.record(PawnLibrary.prepareImport(of: box()))
    }

    private func drawer(for library: PawnLibrary) -> ImportPictureDrawer {
        ImportPictureDrawer(folders: library.folders)
    }

    private func savedPictures(of library: PawnLibrary) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: library.folders.pictures.path).sorted()
    }

    private func namedPictures(of library: PawnLibrary) -> [String] {
        library.entries.values.compactMap(\.picture).sorted()
    }

    @Test func bothStepsGiveWhatOneImportGives() async throws {
        let inTwo = try library(), inOne = try library("Other")
        let recorded = try record(in: inTwo)
        try await drawer(for: inTwo).draw(recorded)
        #expect(try inTwo.refresh())
        #expect(try inOne.importPDF(at: box()) == recorded.report)
        #expect(inTwo.pawns == inOne.pawns && inTwo.sources.map(\.id) == inOne.sources.map(\.id))
        #expect(namedPictures(of: inTwo).count == 2 && namedPictures(of: inTwo) == namedPictures(of: inOne))
        #expect(try savedPictures(of: inTwo) == savedPictures(of: inOne))
        #expect(try !inTwo.refresh(), "nothing is left to read")
    }

    @Test func aPawnCanBePrintedBeforeItsPictureIsSaved() throws {
        let library = try library()
        _ = try record(in: library)
        #expect(library.pawns.map(\.name) == ["Goblin Warrior", "Owlbear"] && namedPictures(of: library).isEmpty)
        var sheet = PawnSheet()
        library.pawns.forEach { sheet.add($0.id) }
        let pdf = SheetExporter(sheet: sheet, library: library, renderer: PawnRenderer(library: library)).pdf()
        #expect(!pdf.data.isEmpty && pdf.undrawn.isEmpty)
    }

    @Test func anImportWhosePicturesNeverCameIsWholeAtTheNextLaunch() throws {
        _ = try record(in: library())
        let next = try library()
        #expect(next.pawns.count == 2 && !next.hasFilesToReadAgain)
        #expect(try next.hasImported(box()))
    }

    @Test func aPawnRenamedOrRemovedWhileItsPictureIsDrawnStaysSo() async throws {
        let library = try library()
        let recorded = try record(in: library)
        let goblin = try #require(library.pawns.first), owlbear = try #require(library.pawns.last)
        try library.rename(goblin.id, to: "Boss")
        try library.remove([owlbear.id])
        try await drawer(for: library).draw(recorded)
        try library.refresh()
        #expect(library.pawns.map(\.name) == ["Boss"] && library.pawns.first?.id == goblin.id)
        #expect(try self.library().pawns.map(\.name) == ["Boss"])
    }

    @Test func aPawnRenamedAfterItsPictureWasSavedKeepsBoth() async throws {
        let library = try library()
        try await drawer(for: library).draw(record(in: library))
        // The app hasn't read the pictures back yet.
        try library.rename(#require(library.pawns.first).id, to: "Boss")
        #expect(library.pawns.map(\.name) == ["Boss", "Owlbear"] && namedPictures(of: library).count == 2)
    }

    @Test func aPDFAnotherAppRemovesMeanwhileLeavesNothing() async throws {
        let library = try library()
        let recorded = try record(in: library)
        try SharedLibrary(folder: library.folders.shared, app: .turnkeeper)
            .remove(sourceID: #require(library.sources.first).id)
        try await drawer(for: library).draw(recorded)
        try library.refresh()
        #expect(library.pawns.isEmpty && library.sources.isEmpty)
        #expect(try savedPictures(of: library).isEmpty)
    }

    @Test func aCustomPawnAddedMeanwhileStays() async throws {
        let library = try library()
        let recorded = try record(in: library)
        let hero = try library.addCustomPawn(NewCustomPawn(image: artImage(variant: 2), name: "Hero"))
        try await drawer(for: library).draw(recorded)
        try library.refresh()
        #expect(library.pawn(id: hero.id)?.name == "Hero" && library.pawns.count == 3)
    }

    @Test func picturesThatCantBeSavedAreToldOfAndThePawnsStay() async throws {
        let library = try library()
        let recorded = try record(in: library)
        let pictures = library.folders.pictures.path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: pictures)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pictures) }
        await #expect(throws: (any Error).self) { try await drawer(for: library).draw(recorded) }
        try library.refresh()
        #expect(library.pawns.count == 2 && namedPictures(of: library).isEmpty)
    }

    /// True while this process has the shared library's database open.
    private func isOpen(_ library: PawnLibrary) -> Bool {
        let database = library.folders.shared.appendingPathComponent("Library.sqlite").resolvingSymlinksInPath().path
        return (0..<getdtablesize()).contains { descriptor in
            var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
            guard fcntl(descriptor, F_GETPATH, &path) == 0 else { return false }
            return URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath().path == database
        }
    }

    @Test func anImportGoingOnInTheBackgroundLetsGoOfTheLibraryAfterEachStep() async throws {
        let library = try library()
        #expect(isOpen(library))
        let recorded = try record(in: library)
        library.close()
        try await drawer(for: library).draw(recorded)
        #expect(!isOpen(library))
        try library.refresh()
        #expect(!isOpen(library) && namedPictures(of: library).count == 2)

        // The next file of the same import, and what another app changes meanwhile.
        _ = try record(in: library)
        #expect(!isOpen(library))
        #expect(try !library.refresh() && !isOpen(library))

        library.open()
        try library.refresh()
        #expect(isOpen(library))
    }

    @Test func aPDFImportedBeforeHasNoPicturesToDraw() async throws {
        let library = try library()
        try library.importPDF(at: box())
        let again = try record(in: library)
        #expect(again.report.wasImported && again.pictures.isEmpty)
        try await drawer(for: library).draw(again)
        #expect(try !library.refresh())
    }
}
