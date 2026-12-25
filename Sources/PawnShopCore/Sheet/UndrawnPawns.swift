import Foundation

/// The pawns an exported or printed sheet shows blank or gray, because their art couldn't be drawn, in the order the
/// pages show them (R5.7). A blank pawn is otherwise noticed only after cutting.
public struct UndrawnPawns: Equatable, Sendable {
    /// How many names the question lists, so it fits an iPhone.
    static let namedAtMost = 3

    public private(set) var names: [String] = []
    private var ids: Set<UUID> = []

    public init() {}

    public var isEmpty: Bool { names.isEmpty }

    /// Adds a pawn once, however often the sheet prints it.
    mutating func add(_ name: String, id: UUID) {
        if ids.insert(id).inserted { names.append(name) }
    }

    /// What to tell the user before the sheet is printed or saved.
    public var explanation: String {
        let more = names.count - Self.namedAtMost
        let listed = names.prefix(Self.namedAtMost) + (more > 0 ? ["\(more) more"] : [])
        let list = listed.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return names.count == 1
            ? "1 pawn can't be drawn: \(list). It comes out blank or gray."
            : "\(names.count) pawns can't be drawn: \(list). They come out blank or gray."
    }
}

/// A sheet made into a PDF.
public struct ExportedSheet: Sendable {
    public let data: Data
    public let undrawn: UndrawnPawns
}
