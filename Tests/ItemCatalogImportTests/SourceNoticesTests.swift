import PawnShopCore
import SourceAttribution
import Testing
@testable import ItemCatalogImport

@Suite struct SourceNoticesTests {
    @Test func namesEachBookOnceUnderItsLicense() throws {
        let catalog = try SourceCatalog(entries: [Self.book("A Core Book", .orc), Self.book("An Old Book", .ogl)])
        let items = [Self.item("1", "A Core Book"), Self.item("2", "A Core Book"), Self.item("3", "An Old Book")]
        let files = try SourceNotices(catalog: catalog).files(for: items)
        #expect(files.map(\.name) == [NoticeWriter.orcFileName, NoticeWriter.oglFileName])
        let line = "A Core Book © 2024, A Publisher"
        #expect(files.first?.text.components(separatedBy: line).count == 2)
        #expect(files.last?.text.contains("An Old Book © 2024, A Publisher") == true)
        #expect(files.last?.text.contains(line) == false)
    }

    @Test func anItemWithoutABookStopsTheImport() throws {
        let notices = SourceNotices(catalog: try SourceCatalog(entries: [Self.book("A Core Book", .orc)]))
        let error = #expect(throws: SourceNoticesError.self) {
            try notices.files(for: [Self.item("1", "A Core Book"), Self.item("2", " ")])
        }
        #expect(error == .itemsWithoutSource(["2"]))
        #expect(error?.description.contains("1 items name no source book: 2") == true)
    }

    @Test func aNoticeFarLargerThanItsCreditsStopsTheImport() throws {
        var book = Self.book("A Core Book", .orc)
        book.notice = String(repeating: "More than credits. ", count: 6_000)
        let notices = SourceNotices(catalog: try SourceCatalog(entries: [book]))
        let error = #expect(throws: SourceNoticesError.self) {
            try notices.files(for: [Self.item("1", "A Core Book")])
        }
        guard case .tooLarge(NoticeWriter.orcFileName, let size, SourceNotices.largestSize) = error else {
            Issue.record("Not refused for its size: \(String(describing: error))")
            return
        }
        #expect(size > SourceNotices.largestSize)
        #expect(error?.description.contains("ORC License.md has \(size) bytes") == true)
    }

    private static func book(_ title: String, _ license: SourceLicense) -> CatalogEntry {
        var entry = CatalogEntry(title: title)
        entry.license = license
        entry.year = 2024
        entry.publisher = "A Publisher"
        entry.credits = [.init(role: "Author", names: ["A. Writer"])]
        return entry
    }

    private static func item(_ id: String, _ source: String) -> CatalogItem {
        var item = CatalogItem(id: id, game: .pathfinder, name: "Item \(id)", level: 1, kind: .equipment)
        item.source = source
        return item
    }
}
