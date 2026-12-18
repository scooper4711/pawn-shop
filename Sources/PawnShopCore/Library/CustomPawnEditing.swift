import Foundation
import SharedLibraries

/// What Edit Custom Pawn changes (R3.6a). A field left nil stays as it is.
public struct CustomPawnEdit: Equatable, Sendable {
    /// The new name; ignored for art pasted onto another app's creature, whose name is that creature's.
    public var name: String?
    /// The creature's new size, only when the user chose another one: a creature without one of the six sizes
    /// shows as Medium, and saving that unchanged must not write Medium.
    public var size: CreatureSize?
    /// How the user's image sits on the pawn; ignored for art chosen from the library.
    public var art: CustomArt?

    public init(name: String? = nil, size: CreatureSize? = nil, art: CustomArt? = nil) {
        self.name = name
        self.size = size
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

    /// Saves what Edit Custom Pawn changed. The size goes to the creature in every app; a blank name is ignored.
    func edit(_ id: UUID, _ edit: CustomPawnEdit) throws {
        guard var pawn = pawn(id: id), keepsOwnSettings(id) else { return }
        if let size = edit.size, creatures[id] != nil, size != creatures[id]?.size {
            try shared.setCustomCreatureSize(size, id: id)
        }
        let name = edit.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !name.isEmpty, !pawn.isCreatureArt { pawn.name = name }
        if let art = edit.art, case .custom(let current) = pawn.art {
            pawn.art = .custom(CustomArt(imageFile: current.imageFile, focus: art.focus, showsName: art.showsName,
                                         scaling: art.scaling))
        }
        try update(pawn)
    }
}
