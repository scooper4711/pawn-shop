import ArtExtraction
import CoreGraphics
import Foundation
import PawnShopCore
import SharedLibraries

/// Edit Pawn (R2.5, R3.6a): what the form starts from, and saving it.
extension LibraryModel {
    /// Saves what Edit Pawn changed.
    func editPawn(_ id: UUID, _ edit: PawnEdit) {
        perform { try $0.edit(id, edit) }
    }

    /// The size a pawn from the shared library has as printed; nil for a custom pawn.
    func ownSize(ofPrintedPawn id: UUID) -> PawnSize? {
        library?.ownSize(ofPrintedPawn: id)
    }

    /// The size of a custom pawn's creature; nil when it has none of the six.
    func creatureSize(ofCustomPawn id: UUID) -> CreatureSize? {
        library?.creatureSize(ofCustomPawn: id)
    }

    /// True when a custom pawn's creature has a stat block, so Turnkeeper shows it too.
    func hasStatBlock(_ id: UUID) -> Bool {
        library?.hasStatBlock(id) ?? false
    }

    /// A custom pawn's own image; nil for art chosen from the library, or when it can't be read.
    func customImage(of pawn: Pawn) -> CGImage? {
        library?.customImageURL(of: pawn).flatMap { try? PawnLibrary.image(at: $0) }
    }
}
