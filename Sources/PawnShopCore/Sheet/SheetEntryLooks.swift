import ArtExtraction
import CoreGraphics
import Foundation

/// A pawn's name, size and printed name of its own on one sheet (#131), over the library's. The same pawn can be
/// on a sheet twice, as "Goblin" and as a Large "Goblin Boss".
public extension SheetEntry {
    /// True when the entry gives its pawn a name, size or printed name of its own, which older versions would
    /// drop on saving (so the sheet saves as format 3).
    var hasOwnLooks: Bool {
        name != nil || size != nil || showsName != nil
    }

    /// Changes with the entry's own looks, for keys that say when a page must be drawn again.
    var looksKey: String {
        "\(name ?? "")|\(size?.rawValue ?? "")|\(showsName.map { "\($0)" } ?? "")"
    }

    /// The pawn as this sheet prints it.
    func applied(to pawn: Pawn) -> Pawn {
        var printed = pawn
        if let name { printed.name = name }
        if let size { printed.resize(to: size) }
        // A name of the sheet's own is always asked for, so a face that can only print as it is gets a band for it.
        if case .pdf = pawn.art, name != nil { printed.sheetPrintsName = true }
        if let showsName {
            if case .custom(var art) = pawn.art {
                art.showsName = showsName
                printed.art = .custom(art)
            } else {
                printed.sheetPrintsName = showsName
            }
        }
        return printed
    }

    /// True when the pawn prints its name on this sheet: the entry's choice, else the pawn's own.
    func printsName(of pawn: Pawn) -> Bool {
        if let showsName { return showsName }
        switch pawn.art {
        case .custom(let art): return art.showsName
        case .pdf: return !pawn.needsName
        case .card, .token, .picture: return true
        }
    }

    /// Gives the entry what the sheet's form chose, keeping only what differs from the library's pawn, so
    /// choosing the library's values again makes it a plain entry (format 1) again.
    mutating func setLooks(name newName: String, size newSize: PawnSize, showsName newShowsName: Bool,
                           over pawn: Pawn) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        name = trimmed.isEmpty || trimmed == pawn.name ? nil : trimmed
        size = newSize == pawn.size ? nil : newSize
        var plain = self
        plain.showsName = nil
        showsName = newShowsName == plain.printsName(of: pawn) ? nil : newShowsName
    }
}

extension Pawn {
    /// Takes the pawn's and its figure's size chosen in Edit Pawn (R2.5b, R2.5c).
    mutating func takeSizes(from settings: PawnSettings) {
        if let size = settings.size { resize(to: size) }
        if let scale = settings.figureScale { figureScale = FigureSize.limited(scale) }
    }

    /// Prints the pawn at `size`: in the library (R2.5b) or on one sheet over that (R12.6a). A face cut from a
    /// PDF is drawn at its outline on the page, so it is scaled by the new outline over the one it prints at now;
    /// other art is drawn at its size's outline.
    mutating func resize(to size: PawnSize) {
        guard size != self.size else { return }
        if case .pdf = art { printScale *= size.outlineSize.height / self.size.outlineSize.height }
        self.size = size
    }
}
