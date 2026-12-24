import ArtExtraction
import CoreGraphics
import Foundation

/// How strips are separated for cutting.
public enum CutStyle: Codable, Hashable, Sendable {
    /// Strips touch, so one cut separates two pawns.
    case sharedLines
    /// Strips are this many points apart, each with its own outline.
    case gaps(CGFloat)

    /// The default gap: a tenth of an inch.
    public static let defaultGap: CGFloat = 7.2

    var spacing: CGFloat {
        switch self {
        case .sharedLines: 0
        case .gaps(let points): max(0, points)
        }
    }
}

/// The paper a sheet is printed on.
public struct PaperSetup: Codable, Hashable, Sendable {
    public var paperSize: CGSize
    /// The area the printer can print, in page coordinates (origin bottom left).
    public var imageableRect: CGRect
    /// The Mac's whole page setup (tabletop-kit's `PageSetupArchive`), so Page Setup and printing start on the
    /// printer and paper chosen, such as a borderless size. Nil for a paper picked on the iPad and in sheets saved
    /// before it was kept; versions that don't know it ignore it.
    public var pageSetup: Data?

    public init(paperSize: CGSize, imageableRect: CGRect, pageSetup: Data? = nil) {
        self.paperSize = paperSize
        self.imageableRect = imageableRect
        self.pageSetup = pageSetup
    }

    /// US Letter with quarter-inch margins.
    public static let letter = PaperSetup(paperSize: CGSize(width: 612, height: 792),
                                          imageableRect: CGRect(x: 18, y: 18, width: 576, height: 756))
}

public struct SheetSettings: Codable, Hashable, Sendable {
    /// The room left by default under each face for a base: the depth of the slot in the bases the app comes with
    /// (`slot_depth` in `pawn-bases/pawn_base.scad`), 6 mm.
    public static let defaultBaseRoom: CGFloat = .millimeters(6)

    public var cutStyle: CutStyle = .sharedLines
    public var showsFoldLine = true
    public var paper: PaperSetup = .letter
    /// Whether each face gets blank room below its foot, so the base's slot hides that room rather than the name.
    public var leavesRoomForBase = false
    /// How much room, in points; kept while `leavesRoomForBase` is off.
    public var baseRoom = SheetSettings.defaultBaseRoom
    /// Whether the sheet's pawns print their names (#172). Off leaves them out, except where a pawn has its own choice
    /// (`SheetEntry.showsName`); on leaves it to each pawn.
    public var printsNames = true

    public init(cutStyle: CutStyle = .sharedLines, showsFoldLine: Bool = true, paper: PaperSetup = .letter) {
        self.cutStyle = cutStyle
        self.showsFoldLine = showsFoldLine
        self.paper = paper
    }

    /// The blank room below each face's foot: `baseRoom` when room is left for a base, else none.
    public var footRoom: CGFloat { leavesRoomForBase ? max(0, baseRoom) : 0 }

    private enum CodingKeys: String, CodingKey {
        case cutStyle, showsFoldLine, paper, leavesRoomForBase, baseRoom, printsNames
    }

    /// Sheets saved before room for a base existed leave none, and those from before `printsNames` print names.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cutStyle = try container.decode(CutStyle.self, forKey: .cutStyle)
        showsFoldLine = try container.decode(Bool.self, forKey: .showsFoldLine)
        paper = try container.decode(PaperSetup.self, forKey: .paper)
        leavesRoomForBase = try container.decodeIfPresent(Bool.self, forKey: .leavesRoomForBase) ?? false
        baseRoom = try container.decodeIfPresent(CGFloat.self, forKey: .baseRoom) ?? Self.defaultBaseRoom
        printsNames = try container.decodeIfPresent(Bool.self, forKey: .printsNames) ?? true
    }

    /// Names left out are the only choice written for `printsNames`, so any other sheet is saved as before it existed.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cutStyle, forKey: .cutStyle)
        try container.encode(showsFoldLine, forKey: .showsFoldLine)
        try container.encode(paper, forKey: .paper)
        try container.encode(leavesRoomForBase, forKey: .leavesRoomForBase)
        try container.encode(baseRoom, forKey: .baseRoom)
        if !printsNames { try container.encode(printsNames, forKey: .printsNames) }
    }
}

/// What a sheet entry prints: a pawn from the library, or an item's card from the catalog.
public enum SheetContent: Hashable, Codable, Sendable {
    case pawn(UUID)
    case item(String)
}

/// A pawn or item card on a sheet, with how many copies to print.
public struct SheetEntry: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var content: SheetContent
    public var count: Int
    /// What the pawn is called and where it is printed, so a device without it can say what is missing (shared
    /// libraries R2.8); nil for an item card, and for a pawn until the sheet is labeled (`PawnLibrary.labeled`).
    public var label: ArtReference?
    /// This sheet's own name for the pawn, over the library's (#131); nil to print the library's.
    public var name: String?
    /// This sheet's own size for the pawn (#131); nil to print the library's.
    public var size: PawnSize?
    /// Whether this sheet prints the pawn's name (#131); nil for the pawn's own choice.
    public var showsName: Bool?

    public init(id: UUID = UUID(), content: SheetContent, count: Int) {
        self.id = id
        self.content = content
        self.count = count
    }

    public init(id: UUID = UUID(), pawnID: UUID, count: Int) {
        self.init(id: id, content: .pawn(pawnID), count: count)
    }

    /// The pawn the entry prints; nil for an item card.
    public var pawnID: UUID? {
        if case .pawn(let id) = content { return id }
        return nil
    }

    /// What a missing pawn's placeholder says: its name and product when the entry is labeled.
    public var missingDescription: String { label?.missingDescription ?? Self.missingPawn }

    /// What a missing pawn's placeholder says without a label.
    public static let missingPawn = "Missing pawn"

    /// The item whose card the entry prints; nil for a pawn.
    public var itemID: String? {
        if case .item(let id) = content { return id }
        return nil
    }

    // A pawn is saved under `pawnID`, as before items, so older versions still open sheets of pawns alone.
    private enum CodingKeys: String, CodingKey { case id, pawnID, itemID, count, label, name, size, showsName }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        count = try container.decode(Int.self, forKey: .count)
        label = try container.decodeIfPresent(ArtReference.self, forKey: .label)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        size = try container.decodeIfPresent(PawnSize.self, forKey: .size)
        showsName = try container.decodeIfPresent(Bool.self, forKey: .showsName)
        if let itemID = try container.decodeIfPresent(String.self, forKey: .itemID) {
            content = .item(itemID)
        } else {
            content = .pawn(try container.decode(UUID.self, forKey: .pawnID))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(count, forKey: .count)
        try container.encodeIfPresent(label, forKey: .label)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(size, forKey: .size)
        try container.encodeIfPresent(showsName, forKey: .showsName)
        switch content {
        case .pawn(let pawnID): try container.encode(pawnID, forKey: .pawnID)
        case .item(let itemID): try container.encode(itemID, forKey: .itemID)
        }
    }
}

/// The pawns and item cards chosen for printing: the contents of a `.pawnsheet` document.
public struct PawnSheet: Codable, Hashable, Sendable {
    public var entries: [SheetEntry] = []
    public var settings = SheetSettings()

    public init(entries: [SheetEntry] = [], settings: SheetSettings = SheetSettings()) {
        self.entries = entries
        self.settings = settings
    }

    private enum CodingKeys: String, CodingKey { case entries, settings }

    /// A sheet another app made leaves its settings out (R12.6, format 2): it gets those of a new sheet.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entries = try container.decode([SheetEntry].self, forKey: .entries)
        settings = try container.decodeIfPresent(SheetSettings.self, forKey: .settings) ?? SheetSettings()
    }

    public var copyCount: Int { entries.reduce(0) { $0 + $1.count } }

    /// How many entries choose for themselves whether their pawn's name prints, whatever `settings.printsNames` says.
    public var ownNameChoiceCount: Int { entries.count { $0.showsName != nil } }

    /// Adds copies of a pawn, to its existing entry when it has one.
    public mutating func add(_ pawnID: UUID, copies: Int = 1) {
        add(.pawn(pawnID), copies: copies)
    }

    /// Adds copies of a pawn or item card, to its existing entry when it has one without looks of its own.
    public mutating func add(_ content: SheetContent, copies: Int = 1) {
        guard copies > 0 else { return }
        if let index = entries.firstIndex(where: { $0.content == content && !$0.hasOwnLooks }) {
            entries[index].count += copies
        } else {
            entries.append(SheetEntry(content: content, count: copies))
        }
    }

    /// Puts a second entry for `entryID`'s pawn right after it, with one copy and the library's looks, to give
    /// it a name or size of its own (#131).
    public mutating func duplicate(_ entryID: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries.insert(SheetEntry(content: entries[index].content, count: 1), at: index + 1)
    }

    /// Adds copies of each pawn or item card, in order.
    public mutating func add(_ contents: [SheetContent], copies: Int = 1) {
        for content in contents { add(content, copies: copies) }
    }

    /// Sets an entry's copies; none removes it.
    public mutating func setCount(_ count: Int, of entryID: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        if count > 0 {
            entries[index].count = count
        } else {
            entries.remove(at: index)
        }
    }

    /// Removes one copy of an entry, and the entry with its last copy.
    public mutating func removeCopy(of entryID: UUID) {
        guard let entry = entries.first(where: { $0.id == entryID }) else { return }
        setCount(entry.count - 1, of: entryID)
    }

    public mutating func remove(_ entryID: UUID) {
        entries.removeAll { $0.id == entryID }
    }
}
