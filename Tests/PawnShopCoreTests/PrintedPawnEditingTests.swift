import CoreGraphics
import Foundation
import Testing
import ArtExtraction
import ArtExtractionTestSupport
@testable import PawnShopCore

/// Edit Pawn on a pawn read from a PDF (R2.5, R2.5b): its name and keywords are its art's note, and the size it
/// prints at is Pawn Shop's own, synced like a custom pawn's settings (R10.2).
@Suite struct PrintedPawnEditingTests {
    let folder = temporaryFolder()
    let goblin = DrawnPawn(rect: CGRect(x: 20, y: 600, width: 81, height: 138), art: artImage(variant: 0),
                           name: "GOBLIN WARRIOR")

    /// A device that imported the same PDF, so its goblin has the same ID.
    func device(_ name: String) throws -> PawnLibrary {
        let pdf = folder.appendingPathComponent("Pathfinder Pawns- Test Box PDF.pdf")
        if !FileManager.default.fileExists(atPath: pdf.path) {
            _ = try writePawnPDF([goblin], named: pdf.lastPathComponent, in: folder)
        }
        let library = try PawnLibrary(folder: folder.appendingPathComponent(name))
        _ = try library.importPDF(at: pdf)
        return library
    }

    func goblinID(in library: PawnLibrary) throws -> UUID {
        try #require(library.pawns.first?.id)
    }

    @Test func aChosenSizePrintsAndStaysBetweenLaunches() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        #expect(library.ownSize(ofPrintedPawn: id) == .medium)
        try library.edit(id, PawnEdit(printedSize: .large))
        #expect(library.pawn(id: id)?.size == .large)
        let reopened = try PawnLibrary(folder: folder.appendingPathComponent("Mac"))
        #expect(reopened.pawn(id: id)?.size == .large)
        #expect(reopened.ownSize(ofPrintedPawn: id) == .medium)
    }

    /// The name Pawn Shop prints on it (R5.6), so a name read wrongly from a label can be put right by hand.
    @Test func aNameGivenByHandStaysBetweenLaunches() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        try library.edit(id, PawnEdit(name: "Goblin Boss"))
        #expect(library.pawn(id: id)?.name == "Goblin Boss")
        let reopened = try PawnLibrary(folder: folder.appendingPathComponent("Mac"))
        #expect(reopened.pawn(id: id)?.name == "Goblin Boss")
    }

    /// What prints, not only what the library says (Maud's finding): the face cut from the PDF is scaled.
    @Test func aChosenSizeScalesTheFaceAndASheetsSizeGoesOnTop() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        let renderer = PawnRenderer(library: library)
        let printed = renderer.uprightSize(of: try #require(library.pawn(id: id))).height
        try library.edit(id, PawnEdit(printedSize: .large))
        let large = try #require(library.pawn(id: id))
        let ratio = { (size: PawnSize) in size.outlineSize.height / PawnSize.medium.outlineSize.height }
        #expect(abs(renderer.uprightSize(of: large).height - printed * ratio(.large)) < 0.01)
        var entry = SheetEntry(pawnID: id, count: 1)
        entry.size = .huge
        #expect(abs(renderer.uprightSize(of: entry.applied(to: large)).height - printed * ratio(.huge)) < 0.01)
        try library.edit(id, PawnEdit(printedSize: .medium))
        #expect(abs(renderer.uprightSize(of: try #require(library.pawn(id: id))).height - printed) < 0.01)
    }

    @Test func itsOwnSizeTakesTheChosenOneAway() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        try library.edit(id, PawnEdit(printedSize: .huge))
        try library.edit(id, PawnEdit(printedSize: .medium))
        #expect(library.pawn(id: id)?.size == .medium)
        #expect(library.own.pawnSettings[id.uuidString] == nil)
        #expect(library.own.customPawnsModified[id.uuidString] == nil)
    }

    @Test func nameAndKeywordsGoToTheArtsNote() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        try library.edit(id, PawnEdit(name: "  Goblin Archer ", tags: ["bow", " Bow", "hood"]))
        let reopened = try PawnLibrary(folder: folder.appendingPathComponent("Mac"))
        let pawn = try #require(reopened.pawn(id: id))
        #expect(pawn.name == "Goblin Archer" && pawn.tags == ["bow", "hood"] && pawn.tagsCorrected)
        #expect(reopened.own.pawnSettings.isEmpty)
    }

    @Test func unchangedKeywordsStayUncorrected() throws {
        let library = try device("Mac")
        let id = try goblinID(in: library)
        try library.edit(id, PawnEdit(tags: []))
        #expect(library.pawn(id: id)?.tagsCorrected == false)
    }

    /// Maud's case: the user's last word is the size taken back, and it reaches the other device.
    @Test func aSizeTakenBackReachesTheOtherDevice() throws {
        let mac = try device("Mac"), pad = try device("Pad")
        let id = try goblinID(in: mac)
        try mac.edit(id, PawnEdit(printedSize: .large))
        let outgoing = try #require(mac.outgoingCustomPawn(id))
        try mac.markSent(outgoing, systemFields: Data("fields 1".utf8))
        let record = RemoteCustomPawn(id: id, payload: outgoing.payload, systemFields: Data("fields 1".utf8))
        #expect(try pad.applyRemote([.saved(record)]))
        #expect(pad.pawn(id: id)?.size == .large)
        try mac.edit(id, PawnEdit(printedSize: .medium))
        #expect(mac.customPawnCandidates() == CustomPawnCandidates(deletions: [id]))
        #expect(try pad.applyRemote([.deleted(id)]))
        #expect(pad.pawn(id: id)?.size == .medium && pad.own.pawnSettings[id.uuidString] == nil)
    }

    /// A record replaces the settings whole: one without a size, made later, takes the size here away.
    @Test func aLaterRecordWithoutASizeTakesItAway() throws {
        let pad = try device("Pad")
        let id = try goblinID(in: pad)
        try pad.edit(id, PawnEdit(printedSize: .large))
        var settings = PawnSettings()
        settings.tags = ["hood"]
        let payload = try CustomPawnPayload(id: id, settings: settings, modified: Date().timeIntervalSinceReferenceDate
                                            + 60).encoded()
        #expect(try pad.applyRemote([.saved(RemoteCustomPawn(id: id, payload: payload,
                                                             systemFields: Data("fields 2".utf8)))]))
        #expect(pad.pawn(id: id)?.size == .medium)
    }
}
