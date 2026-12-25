import ArtExtraction
import CoreGraphics
import Foundation
import Testing
@testable import PawnShopCore

/// One switch for all the names on a sheet (#172).
@Suite struct SheetPrintsNamesTests {
    private let face = PawnFace(pageIndex: 0, rect: CGRect(x: 0, y: 0, width: 72, height: 144), rotation: 0)
    private let goblin: Pawn
    private let hero = Pawn(name: "Hero", size: .medium, art: .custom(CustomArt(imageFile: "hero.png")))
    private let off: SheetSettings

    init() {
        goblin = Pawn(name: "Goblin", size: .medium, art: .pdf(sourceID: "box", front: face, back: face))
        var settings = SheetSettings()
        settings.printsNames = false
        off = settings
    }

    /// What 2.2.0's own code wrote for one pawn, twice, on US Letter, on fewer lines (2026-12-25).
    private static let from220 = """
        {"entries": [{"count": 2, "id": "6B0C5A0E-3B0E-4C39-9A53-0D0F6C1F7A01",
                      "pawnID": "6B0C5A0E-3B0E-4C39-9A53-0D0F6C1F7A02"}],
         "formatVersion": 1, "readerVersion": 6,
         "settings": {"baseRoom": 17.007874015748033, "cutStyle": {"sharedLines": {}}, "leavesRoomForBase": false,
                      "paper": {"imageableRect": [[18, 18], [576, 756]], "paperSize": [612, 792]},
                      "showsFoldLine": true}}
        """

    private func object(_ data: Data) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func printsName(_ entry: SheetEntry, _ pawn: Pawn, on settings: SheetSettings) -> Bool {
        let printed = entry.applied(to: pawn, on: settings)
        if case .custom(let art) = printed.art { return art.showsName }
        return printed.sheetPrintsName ?? !printed.needsName
    }

    // MARK: The file

    @Test func aSheetFrom220PrintsItsNamesAndIsSavedAsItWas() throws {
        let file = try SheetFile(data: Data(Self.from220.utf8))
        #expect(file.sheet.settings.printsNames)
        let saved = try object(file.data()), original = try object(Data(Self.from220.utf8))
        for key in ["entries", "formatVersion", "settings"] {
            #expect((saved[key] as? NSObject) == (original[key] as? NSObject), "\(key)")
        }
    }

    /// Older versions would print the names, and drop the choice on saving.
    @Test func aSheetWithoutNamesIsRefusedByOlderVersions() throws {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        #expect(SheetFile(sheet: PawnSheet(entries: [entry], settings: off)).savedFormatVersion == 4)
        entry.setLooks(SheetPawnLooks(name: "Boss", size: .large, showsName: true), over: goblin, on: off)
        let sheet = PawnSheet(entries: [entry], settings: off)
        let data = try SheetFile(sheet: sheet).data()
        #expect(try object(data)["formatVersion"] as? Int == 4)
        #expect(try SheetFile(data: data).sheet == sheet)
        var again = sheet
        again.settings.printsNames = true
        #expect(SheetFile(sheet: again).savedFormatVersion == 3)
    }

    // MARK: What prints

    @Test func aPawnAddedLaterFollowsTheSheet() {
        var sheet = PawnSheet(settings: off)
        sheet.add(goblin.id)
        sheet.add(hero.id)
        #expect(!printsName(sheet.entries[0], goblin, on: sheet.settings))
        #expect(!printsName(sheet.entries[1], hero, on: sheet.settings))
        sheet.settings.printsNames = true
        #expect(printsName(sheet.entries[0], goblin, on: sheet.settings))
        #expect(printsName(sheet.entries[1], hero, on: sheet.settings))
    }

    @Test(arguments: [true, false]) func aPawnsOwnChoiceWinsBothWays(choice: Bool) {
        for pawn in [goblin, hero] {
            var entry = SheetEntry(pawnID: pawn.id, count: 1)
            entry.showsName = choice
            for settings in [SheetSettings(), off] {
                #expect(printsName(entry, pawn, on: settings) == choice)
                #expect(entry.printsName(of: pawn, on: settings) == choice)
            }
        }
    }

    @Test(arguments: [true, false]) func choosingWhatTheSheetDoesMakesThePawnPlainAgain(printsNames: Bool) {
        var settings = SheetSettings()
        settings.printsNames = printsNames
        for pawn in [goblin, hero] {
            var sheet = PawnSheet(entries: [SheetEntry(pawnID: pawn.id, count: 1)], settings: settings)
            var looks = SheetPawnLooks(name: pawn.name, size: pawn.size, showsName: !printsNames)
            sheet.entries[0].setLooks(looks, over: pawn, on: settings)
            #expect(sheet.entries[0].showsName == !printsNames && sheet.ownNameChoiceCount == 1)
            looks.showsName = printsNames
            sheet.entries[0].setLooks(looks, over: pawn, on: settings)
            #expect(!sheet.entries[0].hasOwnLooks && sheet.ownNameChoiceCount == 0)
        }
    }

    /// The sheet's own name for a pawn prints only when the pawn's own switch is on.
    @Test func anotherNameIsLeftOutTooUntilItsSwitchIsOn() {
        var entry = SheetEntry(pawnID: goblin.id, count: 1)
        entry.setLooks(SheetPawnLooks(name: "Goblin Boss", size: .medium, showsName: false), over: goblin, on: off)
        #expect(entry.showsName == nil && entry.applied(to: goblin, on: off).name == "Goblin Boss")
        #expect(!printsName(entry, goblin, on: off) && !entry.printsName(of: goblin, on: off))
        #expect(printsName(entry, goblin, on: SheetSettings()))
        entry.setLooks(SheetPawnLooks(name: "Goblin Boss", size: .medium, showsName: true), over: goblin, on: off)
        #expect(printsName(entry, goblin, on: off))
    }

    @Test func onLeavesItToEachPawn() {
        var quiet = CustomArt(imageFile: "hero.png")
        quiet.showsName = false
        var unnamed = goblin
        unnamed.needsName = true
        for pawn in [Pawn(name: "Hero", size: .medium, art: .custom(quiet)), unnamed] {
            #expect(!printsName(SheetEntry(pawnID: pawn.id, count: 1), pawn, on: SheetSettings()))
        }
    }
}
