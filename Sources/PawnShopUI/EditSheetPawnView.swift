import ArtExtraction
import PawnShopCore
import SwiftUI

/// Changes how one sheet prints a pawn (#131): a name and size of its own, and whether the name is printed. The
/// library's pawn stays as it is; another sheet prints the library's.
struct EditSheetPawnView: View {
    @Binding var entry: SheetEntry
    let pawn: Pawn
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryModel.self) private var library
    @State private var name: String
    @State private var size: PawnSize
    @State private var showsName: Bool
    @State private var canHideName = true

    init(entry: Binding<SheetEntry>, pawn: Pawn) {
        _entry = entry
        self.pawn = pawn
        let printed = entry.wrappedValue.applied(to: pawn)
        _name = State(initialValue: printed.name)
        _size = State(initialValue: printed.size)
        _showsName = State(initialValue: entry.wrappedValue.printsName(of: pawn))
    }

    var body: some View {
        Form {
            TextField("Name", text: $name)
                // A new name for art that isn't the user's own is printed (Maud on #132).
                .onChange(of: name) {
                    if case .custom = pawn.art { return }
                    if name != pawn.name { showsName = true }
                }
            Picker("Size", selection: $size) {
                ForEach(PawnSize.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Toggle("Print the name", isOn: $showsName)
                .disabled(!canHideName)
            if !canHideName {
                Text("This pawn's name is part of its picture.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Only this sheet changes. The library keeps \(pawn.name), \(pawn.size.displayName).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .task { canHideName = await library.backgroundRenderer?.canHideName(of: pawn) ?? true }
        .padding()
        .frame(width: 340)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    entry.setLooks(name: name, size: size, showsName: showsName, over: pawn)
                    dismiss()
                }
            }
        }
        .sheetToolbar(title: "Edit on This Sheet")
    }
}
