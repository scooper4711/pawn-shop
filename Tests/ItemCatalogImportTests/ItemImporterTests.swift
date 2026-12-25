import AppNotices
import Foundation
import Testing
@testable import ItemCatalogImport
import PawnShopCore
import SourceAttribution

@Suite struct ItemImporterTests {
    let repository: FixtureRepository
    let output = FileManager.default.temporaryDirectory.appendingPathComponent("generated-\(UUID().uuidString)")

    init() throws {
        repository = try FixtureRepository()
        for document in [Documents.potion, Documents.longsword, Documents.fullPlate, Documents.shield] {
            try repository.addItem(document)
        }
        try repository.addItem(Documents.laser, game: "sf2e", folder: "weapons")
        try repository.addItem(Documents.item("Unarmed", type: "weapon", system: [:]), game: "sf2e",
                               folder: "virtual-items")
        try repository.addItem(Documents.item("Fire Effect", type: "effect", system: [:]))
        try repository.addSpell(Documents.acidGrip)
        try repository.addSpell(Documents.shieldCantrip, game: "sf2e")
    }

    @Test func writesEveryItemSortedWithItsLicensesAndReport() throws {
        let report = try ItemImporter(repository: repository.root, outputDirectory: output).run()
        #expect(report.itemCount == 5 && report.kinds[.weapon] == 2)
        #expect(report.spellCount == 2 && report.kinds[.spell] == 1 && report.kinds[.cantrip] == 1)
        #expect(report.markdown.contains("5 items, 2 spells, 0 remaster renames."))
        #expect(report.markdown.contains("- Cantrips: 1"))
        let catalog = ItemCatalog(contentsOf: output.appendingPathComponent("Items/items.json"))
        #expect(catalog.items.map(\.name)
                == ["Full Plate", "Healing Potion", "Longsword", "Steel Shield", "Laser Pistol", "Acid Grip",
                    "Shield"])
        #expect(catalog.item(id: "starfinder/Shield")?.kind == .cantrip)
        #expect(catalog.items[4].id == "starfinder/LaserPistol" && catalog.items[4].game == .starfinder)
        let licenses = output.appendingPathComponent("Items/Licenses")
        #expect(try FileManager.default.contentsOfDirectory(atPath: licenses.path).sorted()
                == ["ORC License.md", LicenseText.preparedFileName])
        #expect(LicenseText.prepared(in: licenses)?.map(\.title) == ["ORC License"])
        let notice = try String(contentsOf: licenses.appendingPathComponent("ORC License.md"), encoding: .utf8)
        #expect(notice.contains("Pathfinder GM Core ©") && notice.contains("Pathfinder Player Core ©"))
    }

    @Test func aBookNobodyKnowsStopsTheImportAndKeepsTheEarlierFiles() throws {
        let importer = ItemImporter(repository: repository.root, outputDirectory: output)
        try importer.run()
        let before = try Data(contentsOf: output.appendingPathComponent("Items/items.json"))
        try repository.addItem(Documents.item("Rope", type: "equipment", system: [
            "publication": ["title": "A Book Nobody Wrote"]
        ]))
        let error = #expect(throws: AttributionError.self) { try importer.run() }
        #expect(error?.description.contains("A Book Nobody Wrote: not in the catalog") == true)
        #expect(try Data(contentsOf: output.appendingPathComponent("Items/items.json")) == before)
    }

    @Test func importingTwiceGivesTheSameBytes() throws {
        let importer = ItemImporter(repository: repository.root, outputDirectory: output)
        try importer.run()
        let first = try Data(contentsOf: output.appendingPathComponent("Items/items.json"))
        try importer.run()
        #expect(try Data(contentsOf: output.appendingPathComponent("Items/items.json")) == first)
    }

    @Test func reportsAMissingRepository() {
        let importer = ItemImporter(repository: output.appendingPathComponent("missing"), outputDirectory: output)
        #expect(throws: (any Error).self) { try importer.run() }
    }
}
