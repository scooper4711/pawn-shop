import PawnShopCore
import SwiftUI

/// A pawn being edited on one sheet: the sheet's entry, and the library's pawn it prints.
struct SheetPawnEdit: Identifiable {
    let entryID: UUID
    let pawn: Pawn

    var id: UUID { entryID }
}

extension View {
    /// Opens Edit on This Sheet for `edit`.
    ///
    /// It belongs on the window, not on the row in the sheet's list: on the iPad, a form opened from a list row was
    /// made anew each time the document saved itself, which lost what had been typed (#168).
    func editsPawn(_ edit: Binding<SheetPawnEdit?>, on sheet: Binding<PawnSheet>) -> some View {
        self.sheet(item: edit) { edit in
            EditSheetPawnView(entry: sheet.entry(of: edit), pawn: edit.pawn, settings: sheet.wrappedValue.settings)
        }
    }
}

private extension Binding where Value == PawnSheet {
    /// The edited entry. One that has left the sheet meanwhile reads as a new entry, and changes to it go nowhere.
    func entry(of edit: SheetPawnEdit) -> Binding<SheetEntry> {
        Binding<SheetEntry> {
            wrappedValue.entries.first { $0.id == edit.entryID }
                ?? SheetEntry(id: edit.entryID, pawnID: edit.pawn.id, count: 1)
        } set: { changed in
            guard let index = wrappedValue.entries.firstIndex(where: { $0.id == edit.entryID }) else { return }
            wrappedValue.entries[index] = changed
        }
    }
}
