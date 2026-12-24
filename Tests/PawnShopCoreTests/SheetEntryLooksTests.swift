import ArtExtraction
import CoreGraphics
import Foundation
import Testing
import ArtExtractionTestSupport
@testable import PawnShopCore

@Suite struct SheetEntryLooksTests {
    private let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 0, width: 72, height: 144), rotation: 0)
    private let goblin: Pawn
    private let hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))

    init() {
        goblin = Pawn(name: "Goblin", size: .medium, art: .pdf(sourceID: "box", front: face, back: face))
    }

    private func format(of sheet: PawnSheet) throws -> Int? {
        let json = try JSONSerialization.jsonObject(with: SheetFile(sheet: sheet).data()) as? [String: Any]
        return json?["formatVersion"] as? Int
    }

    @Test func aSheetWithLooksOfItsOwnSavesAsFormat3AndOpens() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(name: "Goblin Boss", size: .large, showsName: true, over: goblin)
        let sheet = PawnSheet(entries: [entry])
        #expect(try format(of: sheet) == 3)
        #expect(try SheetFile(data: SheetFile(sheet: sheet).data()).sheet == sheet)
    }

    @Test func aSheetWithoutLooksOfItsOwnStaysFormat1() throws {
        #expect(try format(of: PawnSheet(entries: [SheetEntry(pawnID: goblin.id, count: 2)])) == 1)
    }

    @Test func choosingTheLibrarysLooksAgainGoesBackToFormat1() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(name: "Goblin Boss", size: .large, showsName: true, over: goblin)
        entry.setLooks(name: " Goblin ", size: .medium, showsName: true, over: goblin)
        #expect(!entry.hasOwnLooks && entry.looksKey == SheetEntry(pawnID: goblin.id, count: 1).looksKey)
        #expect(try format(of: PawnSheet(entries: [entry])) == 1)
    }

    @Test func aSheetPrintsItsOwnNameAndScalesAPDFFace() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(name: "Goblin Boss", size: .large, showsName: true, over: goblin)
        #expect(entry.looksKey != SheetEntry(pawnID: goblin.id, count: 1).looksKey)
        let printed = entry.applied(to: goblin)
        #expect(printed.name == "Goblin Boss" && printed.size == .large && printed.sheetPrintsName == true)
        #expect(printed.printScale == PawnSize.large.outlineSize.height / PawnSize.medium.outlineSize.height)
        let renderer = PawnRenderer(library: try PawnLibrary(folder: temporaryFolder()))
        #expect(renderer.uprightSize(of: printed).height > renderer.uprightSize(of: goblin).height)
    }

    @Test func aCustomPawnsPrintedNameIsTheSheetsChoice() {
        var entry = SheetEntry(pawnID: hero.id, count: 1)
        #expect(entry.printsName(of: hero))
        entry.setLooks(name: "Hero", size: .medium, showsName: false, over: hero)
        guard case .custom(let art) = entry.applied(to: hero).art else { Issue.record("not custom"); return }
        #expect(!art.showsName && entry.applied(to: hero).sheetPrintsName == nil && entry.showsName == false)
    }

    @Test func aSheetCanHideTheNameOfArtThatAlwaysPrintsOne() {
        let saved = Pawn(name: "Ogre", size: .large, art: .picture(PictureArt(sourceID: "box", picture: "ogre.png")))
        var entry = SheetEntry(pawnID: saved.id, count: 1)
        #expect(entry.printsName(of: saved) && entry.applied(to: saved).sheetPrintsName == nil)
        entry.setLooks(name: "Ogre", size: .large, showsName: false, over: saved)
        #expect(entry.applied(to: saved).sheetPrintsName == false && entry.showsName == false)
    }

    @Test func aSheetCanHideTheNameOfAPawnFromAPDF() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        #expect(entry.printsName(of: goblin) && entry.applied(to: goblin).sheetPrintsName == nil)
        entry.setLooks(name: "Goblin", size: .medium, showsName: false, over: goblin)
        #expect(entry.applied(to: goblin).sheetPrintsName == false)
        #expect(try format(of: PawnSheet(entries: [entry])) == 3)
    }

    /// A face without a figure prints its new name only when asked to, and the form's switch is on by default.
    @Test func aPDFPawnRenamedOnTheSheetAsksForItsName() {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(name: "Goblin Boss", size: .medium, showsName: true, over: goblin)
        #expect(entry.showsName == nil && entry.applied(to: goblin).sheetPrintsName == true)
        entry.setLooks(name: "Goblin Boss", size: .medium, showsName: false, over: goblin)
        #expect(entry.applied(to: goblin).sheetPrintsName == false)
    }

    @Test func aFaceThatCantBeReadPrintsAsTodayWithoutACopyright() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(name: "Goblin Boss", size: .medium, showsName: true, over: goblin)
        let renderer = PawnRenderer(library: try PawnLibrary(folder: temporaryFolder()))
        let printed = entry.applied(to: goblin)
        #expect(renderer.copyrightLine(of: printed, side: .front) == nil)
        #expect(renderer.thumbnail(of: printed, height: 100) != nil)
    }

    @Test func addingFromTheLibraryLeavesAnEditedEntryAlone() {
        var sheet = PawnSheet(entries: [SheetEntry(pawnID: goblin.id, count: 1)])
        sheet.duplicate(sheet.entries[0].id)
        sheet.entries[1].setLooks(name: "Goblin Boss", size: .large, showsName: false, over: goblin)
        sheet.add(goblin.id, copies: 2)
        #expect(sheet.entries.map(\.count) == [3, 1] && sheet.entries[1].name == "Goblin Boss")
        sheet.entries.remove(at: 0)
        sheet.add(goblin.id)
        #expect(sheet.entries.count == 2 && !sheet.entries[1].hasOwnLooks)
    }

    @Test func olderSheetsReadWithoutLooks() throws {
        let entry = try JSONDecoder().decode(SheetEntry.self, from: Data(
            #"{"id":"\#(UUID().uuidString)","pawnID":"\#(UUID().uuidString)","count":1}"#.utf8))
        #expect(!entry.hasOwnLooks)
    }
}
