import CoreGraphics
import Foundation
import Testing
import ArtExtraction
import ArtExtractionTestSupport
@testable import PawnShopCore

/// A pawn's size follows it when its art gets another ID (R2.5b, #134). Importing another product with the same art
/// does that, and so does reading a PDF again, to a copy whose label the first reading missed: it joins the named
/// pawn.
@Suite struct SettingsCarryingTests {
    let folder = temporaryFolder()
    let named = DrawnPawn(rect: CGRect(x: 20, y: 600, width: 81, height: 138), art: artImage(variant: 0),
                          name: "WARRIOR")

    /// A library that holds the warrior and a copy without a name, the twin.
    struct Device {
        let library: PawnLibrary
        let warrior: UUID
        let twin: UUID
    }

    func device(_ name: String) throws -> Device {
        var copy = named
        copy.rect.origin.x = 300
        let box = folder.appendingPathComponent("Mystery Box PDF.pdf")
        if !FileManager.default.fileExists(atPath: box.path) {
            _ = try writePawnPDF([named, copy], named: box.lastPathComponent, in: folder)
        }
        let library = try PawnLibrary(folder: folder.appendingPathComponent(name))
        try library.commit(prepareArt(of: box, missingLabelsIn: [copy.rect]))
        return Device(library: library, warrior: try #require(library.pawns.first { !$0.needsName }).id,
                      twin: try #require(library.pawnsNeedingNames.first).id)
    }

    /// Reads the device's PDF again, so that the twin's ID becomes an old one of the warrior's.
    func readAgain(_ name: String) throws -> PawnLibrary {
        let library = try reopened(name)
        try markReadByAnOlderReader(library)
        let next = try reopened(name)
        try next.commitReadAgain(PawnLibrary.prepareImport(of: folder.appendingPathComponent("Mystery Box PDF.pdf")))
        return next
    }

    func reopened(_ name: String) throws -> PawnLibrary {
        try PawnLibrary(folder: folder.appendingPathComponent(name))
    }

    /// Chooses a size, as if at `time`.
    func choose(_ size: PawnSize, for id: UUID, at time: Double, in library: PawnLibrary) throws {
        try library.edit(id, PawnEdit(printedSize: size))
        library.own.customPawnsModified[id.uuidString] = time
        try library.saveOwn()
    }

    /// The record `library` sends for a pawn's settings, once the server took it.
    func sent(_ id: UUID, from library: PawnLibrary) throws -> RemoteCustomPawn {
        let outgoing = try #require(library.outgoingCustomPawn(id))
        let fields = Data("fields \(id)".utf8)
        try library.markSent(outgoing, systemFields: fields)
        return RemoteCustomPawn(id: id, payload: outgoing.payload, systemFields: fields)
    }

    /// A pawn's print gives the art its ID before a card's does.
    @Test func aCardsSizeStaysWhenItsPawnBoxIsImportedLater() throws {
        let library = try reopened("Mac")
        try library.importPDF(at: writeCardDeck(threeCards, in: folder))
        let card = try #require(library.pawns.first { $0.name == "Aeon, Arbiter" })
        try library.edit(card.id, PawnEdit(printedSize: .huge))
        let pawn = DrawnPawn(rect: named.rect, art: creatureArt(variant: 0), name: "AEON, ARBITER")
        try library.importPDF(at: writePawnPDF([pawn], named: "Pathfinder Bestiary Pawn Box.pdf", in: folder))
        let joined = try #require(library.pawns.first { $0.name == "Aeon, Arbiter" })
        #expect(joined.id != card.id && joined.appearances.count == 2 && joined.size == .huge)
        #expect(try reopened("Mac").pawn(id: card.id)?.size == .huge)
    }

    @Test func aSizeGoesAlongWithItsTime() throws {
        let before = try device("Mac"), warrior = before.warrior, twin = before.twin
        try choose(.huge, for: twin, at: 100, in: before.library)
        let after = try readAgain("Mac")
        #expect(after.pawns.map(\.id) == [warrior] && after.pawn(id: twin)?.size == .huge)
        #expect(Array(after.own.pawnSettings.keys) == [warrior.uuidString])
        #expect(after.own.customPawnsModified == [warrior.uuidString: 100])
        #expect(try reopened("Mac").own == after.own, "the move is saved")
    }

    @Test(arguments: [(warriorAt: 100.0, twinAt: 200.0, size: PawnSize.huge),
                      (warriorAt: 200, twinAt: 100, size: .large), (warriorAt: 100, twinAt: 100, size: .large)])
    func ofTwoSizesTheLaterStays(warriorAt: Double, twinAt: Double, size: PawnSize) throws {
        let before = try device("Mac"), warrior = before.warrior, twin = before.twin
        try choose(.large, for: warrior, at: warriorAt, in: before.library)
        try choose(.huge, for: twin, at: twinAt, in: before.library)
        let after = try readAgain("Mac")
        #expect(after.pawn(id: warrior)?.size == size)
        #expect(after.own.customPawnsModified == [warrior.uuidString: max(warriorAt, twinAt)])
    }

    @Test func aSecondReadingChangesNothing() throws {
        let before = try device("Mac"), twin = before.twin
        try choose(.huge, for: twin, at: 100, in: before.library)
        let after = try readAgain("Mac")
        let (own, changes) = (after.own, after.customPawnChanges)
        #expect(try !after.carrySettingsOfRekeyedArt())
        #expect(after.own == own && after.customPawnChanges == changes)
    }

    @Test func settingsNothingAnswersToStay() throws {
        let library = try device("Mac").library
        let creature = UUID()
        library.own.pawnSettings[creature.uuidString] = PawnSettings()
        #expect(try !library.carrySettingsOfRekeyedArt())
        #expect(library.own.pawnSettings[creature.uuidString] != nil)
    }

    /// Another app added the art since this one last read the shared library (Maud).
    @Test func settingsOfArtNotReadYetStay() throws {
        let library = try device("Mac").library
        let id = try #require(library.pawns.first).id
        library.own.pawnSettings[id.uuidString] = PawnSettings()
        library.entries[id] = nil
        #expect(try !library.carrySettingsOfRekeyedArt() && library.customPawnChanges == 0)
    }

    /// The device that read the PDF again sends the new ID's record and deletes the old one's.
    @Test func theOldRecordGoesAndTheNewOneIsSent() throws {
        let before = try device("Mac"), warrior = before.warrior, twin = before.twin
        try choose(.huge, for: twin, at: 100, in: before.library)
        _ = try sent(twin, from: before.library)
        let after = try readAgain("Mac")
        #expect(after.customPawnCandidates() == CustomPawnCandidates(saves: [warrior], deletions: [twin]))
        #expect(after.customPawnChanges > 0, "syncing is told")
    }

    /// A device that hasn't read the PDF again still sends the old ID; a later size there wins here.
    @Test func anOldIDsRecordFromAnotherDeviceIsCarried() throws {
        let pad = try device("Pad"), warrior = pad.warrior, twin = pad.twin
        try choose(.large, for: warrior, at: 100, in: device("Mac").library)
        let mac = try readAgain("Mac")
        try choose(.huge, for: twin, at: 200, in: pad.library)
        #expect(try mac.applyRemote([.saved(sent(twin, from: pad.library))]))
        #expect(mac.pawn(id: warrior)?.size == .huge)
        #expect(mac.customPawnCandidates() == CustomPawnCandidates(saves: [warrior], deletions: [twin]))
    }

    /// Maud's case: the other device gets both changes before it reads its PDF again. It keeps the size it can't
    /// use yet, sends no deletion of it, and prints at it once its own art has the new ID.
    @Test func aDeviceThatReadsAgainLaterKeepsTheSizeUntilThen() throws {
        let mac = try device("Mac"), pad = try device("Pad"), twin = mac.twin
        try choose(.huge, for: twin, at: 100, in: mac.library)
        let old = try sent(twin, from: mac.library)
        #expect(try pad.library.applyRemote([.saved(old)]))
        let new = try sent(mac.warrior, from: readAgain("Mac"))
        // The record for an ID the art doesn't have yet: the twin is still a pawn of its own here.
        let later = UUID()
        let unknown = try RemoteCustomPawn(id: later, payload: CustomPawnPayload(
            id: later, settings: try #require(CustomPawnPayload(data: new.payload)).settings, modified: 100).encoded(),
                                           systemFields: Data("fields later".utf8))
        #expect(try pad.library.applyRemote([.deleted(twin), .saved(new), .saved(unknown)]))
        #expect(pad.library.pawn(id: twin)?.size == .medium && pad.library.pawn(id: pad.warrior)?.size == .huge)
        #expect(pad.library.own.pawnSettings[later.uuidString]?.size == .huge)
        #expect(pad.library.customPawnCandidates().isEmpty, "nothing is sent back or deleted")
        let after = try readAgain("Pad")
        #expect(after.pawns.map(\.id) == [mac.warrior] && after.pawn(id: twin)?.size == .huge)
        #expect(after.own.pawnSettings[later.uuidString]?.size == .huge)
        #expect(after.customPawnCandidates().isEmpty)
    }
}
