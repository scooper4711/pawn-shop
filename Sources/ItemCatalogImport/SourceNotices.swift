import Foundation
import PawnShopCore
import SourceAttribution

/// The ORC and OGL notices for the imported items and spells. They name every source book the text came from, with
/// Tabletop Kit's `SourceAttribution`. An item whose book can't be named stops the import, so none ships without
/// its book's notice.
struct SourceNotices {
    var catalog: SourceCatalog

    /// The source books of `items`, with how many items each gave.
    static func sources(of items: [CatalogItem]) throws -> SourceTally {
        let unnamed = items.filter { $0.source.trimmingCharacters(in: .whitespaces).isEmpty }
        guard unnamed.isEmpty else { throw SourceNoticesError.itemsWithoutSource(unnamed.map(\.id)) }
        return items.reduce(into: SourceTally()) { $0.add($1.source) }
    }

    func files(for items: [CatalogItem]) throws -> [NoticeFile] {
        try NoticeWriter.notices(for: Self.sources(of: items), catalog: catalog)
    }
}

/// Why the notices weren't written, beyond what `AttributionError` says about a book.
enum SourceNoticesError: Error, Equatable, CustomStringConvertible {
    case itemsWithoutSource([String])

    var description: String {
        switch self {
        case .itemsWithoutSource(let ids):
            "Writing the license notices failed: \(ids.count) items name no source book: \(ids.joined(separator: ", "))"
        }
    }
}
