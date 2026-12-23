import Foundation

/// A pawn's settings follow it when its art gets another ID (R2.5b), as the shared library's note does.
extension PawnLibrary {
    /// Moves the settings kept under an old ID of art to the art's ID now, and saves when any moved. The old ID's
    /// record is then deleted from iCloud, and the new one sent. True when any moved.
    @discardableResult
    func carrySettingsOfRekeyedArt() throws -> Bool {
        let moves = try own.pawnSettings.keys.sorted().compactMap { key in
            try UUID(uuidString: key).flatMap(artRekeyed(from:)).map { (old: key, new: $0.uuidString) }
        }
        guard !moves.isEmpty else { return false }
        for move in moves { own.moveSettings(from: move.old, to: move.new) }
        customPawnChanges += moves.count
        try own.save(to: folder)
        return true
    }

    /// The ID of the art that answers to `id`, an ID that is no art's or creature's own anymore. Nil for an ID still
    /// in use, and for one nothing answers to, such as a creature's that hasn't arrived yet.
    private func artRekeyed(from id: UUID) throws -> UUID? {
        guard entries[id] == nil, !keepsOwnSettings(id) else { return nil }
        // Art another app added since the last reading answers to its own ID.
        return try shared.artEntry(id: id).flatMap { $0.id == id ? nil : $0.id }
    }
}

extension OwnLibrary {
    /// Moves a pawn's settings, with the time they changed, to another ID. Of the settings under both, the ones
    /// changed later stay.
    mutating func moveSettings(from old: String, to new: String) {
        let settings = pawnSettings.removeValue(forKey: old)
        let modified = customPawnsModified.removeValue(forKey: old)
        if pawnSettings[new] != nil, customPawnsModified[new] ?? 0 >= modified ?? 0 { return }
        pawnSettings[new] = settings
        customPawnsModified[new] = modified
    }
}
