import CoreGraphics
import Foundation
import Testing
import ArtExtractionTestSupport
@testable import PawnShopCore

/// A label PDFKit couldn't read when a PDF was imported (tabletop-kit#232), and could when it was read again.
@Suite struct UnreadLabelTests {
    static let standIn = "Unknown Mystery Box"

    let folder = temporaryFolder()
    let first = DrawnPawn(rect: CGRect(x: 20, y: 600, width: 81, height: 138), art: artImage(variant: 0),
                          name: "WARRIOR")

    var second: DrawnPawn {
        var pawn = first
        pawn.rect.origin.x = 300
        return pawn
    }

    /// The library after a first read that missed the label of the pawn `unread`.
    func library(printing pawns: [DrawnPawn], unread: DrawnPawn) throws -> (library: PawnLibrary, box: URL) {
        let library = try PawnLibrary(folder: folder.appendingPathComponent("Library"))
        let box = try writePawnPDF(pawns, named: "Mystery Box PDF.pdf", in: folder)
        try library.commit(prepareArt(of: box, missingLabelsIn: [unread.rect]))
        return (library, box)
    }

    /// Reads the PDF again as after a newer reader, with every label readable.
    func readAgain(_ box: URL) throws -> PawnLibrary {
        let folder = folder.appendingPathComponent("Library")
        try markReadByAnOlderReader(PawnLibrary(folder: folder))
        let library = try PawnLibrary(folder: folder)
        try #require(library.filesToReadAgain == [box])
        try library.commitReadAgain(PawnLibrary.prepareImport(of: box))
        return library
    }

    @Test func aPawnTakesItsNameWhenItsLabelIsRead() throws {
        let (before, box) = try library(printing: [first], unread: first)
        let nameless = try #require(before.pawnsNeedingNames.first)
        #expect(before.pawns.map(\.name) == [Self.standIn])

        let after = try readAgain(box)
        #expect(after.pawns.map(\.name) == ["Warrior"] && after.pawnsNeedingNames.isEmpty)
        #expect(after.pawn(id: nameless.id)?.name == "Warrior")
    }

    @Test func aNameTheUserGaveStays() throws {
        let (before, box) = try library(printing: [first], unread: first)
        let nameless = try #require(before.pawnsNeedingNames.first)
        try before.rename(nameless.id, to: "Masked Duelist")

        let after = try readAgain(box)
        #expect(after.pawns.map(\.name) == ["Masked Duelist"])
        #expect(after.pawn(id: nameless.id)?.name == "Masked Duelist")
    }

    @Test(arguments: [0, 1])
    func copiesComeTogetherWhenEveryLabelIsRead(unread: Int) throws {
        let printed = [first, second]
        let (before, box) = try library(printing: printed, unread: printed[unread])
        let twin = try #require(before.pawnsNeedingNames.first)
        let named = try #require(before.pawns.first { !$0.needsName })
        #expect(before.pawns.count == 2 && before.pawns.allSatisfy { $0.appearances.map(\.copies) == [1] })

        let after = try readAgain(box)
        #expect(after.pawns.map(\.name) == ["Warrior"])
        #expect(after.pawns.first?.appearances.map(\.copies) == [2])
        #expect(after.pawn(id: named.id)?.name == "Warrior")
        #expect(after.pawn(id: twin.id)?.name == "Warrior")
    }
}
