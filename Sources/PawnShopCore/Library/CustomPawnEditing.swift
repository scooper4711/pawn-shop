import ArtExtraction
import Foundation
import SharedLibraries

/// What Edit Pawn changes (R2.5, R3.6a). A field left nil stays as it is.
public struct PawnEdit: Equatable, Sendable {
    /// The new name; ignored for art pasted onto another app's creature, whose name is that creature's.
    public var name: String?
    /// A custom creature's new size, only when the user chose another one: a creature without one of the six
    /// sizes shows as Medium, and saving that unchanged must not write Medium.
    public var size: CreatureSize?
    /// The size a pawn read from a PDF prints at (R2.5b); its own size takes a chosen one away.
    public var printedSize: PawnSize?
    /// The user's keywords, which tagging then keeps.
    public var tags: [String]?
    /// How the user's image sits on the pawn; ignored for art chosen from the library.
    public var art: CustomArt?

    public init(name: String? = nil, size: CreatureSize? = nil, printedSize: PawnSize? = nil, tags: [String]? = nil,
                art: CustomArt? = nil) {
        self.name = name
        self.size = size
        self.printedSize = printedSize
        self.tags = tags
        self.art = art
    }
}

/// Editing a custom pawn after adding it (R3.6a): its creature's name and size, which every app shares, and how
/// its image sits on it, which is Pawn Shop's own.
public extension PawnLibrary {
    /// The size of a custom pawn's creature; nil when it has none of the six, or isn't a custom creature.
    func creatureSize(ofCustomPawn id: UUID) -> CreatureSize? {
        creatures[id]?.size
    }

    /// True when a custom pawn's creature has a stat block, so Turnkeeper shows it too.
    func hasStatBlock(_ id: UUID) -> Bool {
        creatures[id]?.hasStatBlock == true
    }

    /// The file of a custom pawn's own image; nil for art chosen from the library.
    func customImageURL(of pawn: Pawn) -> URL? {
        guard case .custom(let art) = pawn.art else { return nil }
        return customFolder.appendingPathComponent(art.imageFile)
    }

    /// The size a pawn from the shared library (a pawn box's, a token, a card or a saved picture) has as printed;
    /// nil for a custom pawn.
    func ownSize(ofPrintedPawn id: UUID) -> PawnSize? {
        entries[id]?.size
    }

    /// Saves what Edit Pawn changed (R2.5, R3.6a). A custom creature's size goes to the creature in every app; a
    /// PDF pawn's size is Pawn Shop's own. A blank name is ignored.
    func edit(_ id: UUID, _ edit: PawnEdit) throws {
        guard var pawn = pawn(id: id) else { return }
        var sizeChanged = false
        if keepsOwnSettings(id) {
            if let size = edit.size, creatures[id] != nil, size != creatures[id]?.size {
                try shared.setCustomCreatureSize(size, id: id)
            }
            if let art = edit.art, case .custom(let current) = pawn.art {
                pawn.art = .custom(CustomArt(imageFile: current.imageFile, focus: art.focus,
                                             showsName: art.showsName, scaling: art.scaling,
                                             scale: art.scale))
            }
        } else if let entry = entries[id] {
            sizeChanged = edit.printedSize.map { keepPrintedSize($0, of: entry.id, printed: entry.size) } ?? false
        } else {
            return
        }
        // The size is saved first, so a failing note can't leave it changed in memory only.
        if sizeChanged { try saveOwn() }
        pawn.take(name: edit.name, tags: edit.tags)
        try update(pawn)
    }
}

extension PawnLibrary {
    /// Keeps the size a PDF pawn prints at, without saving, and notes the change for syncing (R10.2). Its own size
    /// takes the setting away, and settings with nothing left go. True when anything changed.
    func keepPrintedSize(_ size: PawnSize, of id: UUID, printed: PawnSize) -> Bool {
        let key = id.uuidString
        let current = own.pawnSettings[key] ?? PawnSettings()
        var settings = current
        settings.size = size == printed ? nil : size
        guard settings != current else { return false }
        let isEmpty = settings == PawnSettings()
        own.pawnSettings[key] = isEmpty ? nil : settings
        own.customPawnsModified[key] = isEmpty ? nil : Date().timeIntervalSinceReferenceDate
        customPawnChanges += 1
        return true
    }
}

extension Pawn {
    /// Takes the user's name and keywords from Edit Pawn: a blank or unchanged name is ignored, and so is any name
    /// for art pasted onto another app's creature.
    mutating func take(name: String?, tags: [String]?) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty, trimmed != self.name, !isCreatureArt {
            self.name = trimmed
            needsName = false
            suggestedName = ""
        }
        if let tags, PawnTags.cleaned(tags) != self.tags {
            self.tags = PawnTags.cleaned(tags)
            tagsCorrected = true
        }
    }
}
