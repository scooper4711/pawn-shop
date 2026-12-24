import ArtExtraction
import PawnShopCore
import SharedLibraries
import SwiftUI

/// Changes any pawn in the library (R2.5, R3.6a): its name and keywords; its size, which for a custom pawn is its
/// creature's in every app and for a pawn read from a PDF is Pawn Shop's own; and how the user's image sits on it.
/// Art chosen from the library prints as its PDF prints it, so it has no placement; art pasted onto another app's
/// creature keeps that creature's name and size.
struct EditPawnView: View {
    let pawn: Pawn
    @Environment(LibraryModel.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var image: CGImage?
    @State private var name = ""
    @State private var size = CreatureSize.medium
    /// The size the creature had, to write a size only when the user chose another (Medium stands for none).
    @State private var startingSize = CreatureSize.medium
    @State private var art: CustomArt
    @State private var keywords = ""
    /// A PDF pawn's size, and the one it has as printed; nil for any other pawn.
    @State private var printedSize: PawnSize?
    @State private var ownSize: PawnSize?
    /// How large a PDF pawn shows its figure (R2.5c), and the most its outline holds; nil without one to resize.
    @State private var figureScale: Double
    @State private var largestFigure: Double?

    /// The art starts here, not in `start()`, so the preview and the size slider show the pawn's own from the first
    /// frame.
    init(pawn: Pawn) {
        self.pawn = pawn
        _figureScale = State(initialValue: pawn.figureScale)
        if case .custom(let current) = pawn.art {
            _art = State(initialValue: current)
        } else {
            _art = State(initialValue: CustomArt(imageFile: ""))
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            if hasOwnImage {
                CustomPawnPreview(image: image, name: name, size: size.pawnSize, art: $art)
                    .frame(width: 200, height: 300)
            } else if largestFigure != nil {
                PawnThumbnail(pawn: pawn.showingFigure(at: figureScale), pixelHeight: 600)
                    .frame(width: 200, height: 300)
            }
            Form {
                nameField
                if pawn.isCustomCreature { creatureSizeFields }
                if ownSize != nil { printedSizeField }
                if let largestFigure { FigureSizeSlider(scale: $figureScale, largest: largestFigure) }
                keywordsField
                if hasOwnImage { placementFields }
            }
            .frame(width: 300)
        }
        .padding()
        .onAppear(perform: start)
        .task {
            guard library.ownSize(ofPrintedPawn: pawn.id) != nil else { return }
            largestFigure = await library.backgroundRenderer?.largestFigureScale(of: pawn)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
        }
        .sheetToolbar(title: "Edit Pawn")
    }

    /// True when the pawn is drawn from the user's own image, which has a placement.
    private var hasOwnImage: Bool {
        if case .custom = pawn.art { return true }
        return false
    }

    /// Art pasted onto another app's creature has that creature's name, which only that app changes (R3.5a).
    @ViewBuilder private var nameField: some View {
        if pawn.isCreatureArt {
            LabeledContent("Name", value: pawn.name)
        } else {
            TextField("Name", text: $name)
        }
    }

    @ViewBuilder private var creatureSizeFields: some View {
        Picker("Size", selection: $size) {
            ForEach(CreatureSize.allCases, id: \.self) { Text($0.trait).tag($0) }
        }
        if library.hasStatBlock(pawn.id) {
            Text("Its name and size change in Turnkeeper too.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The size a PDF pawn prints at from now on, on every sheet it's added to (R2.5b).
    @ViewBuilder private var printedSizeField: some View {
        Picker("Size", selection: $printedSize) {
            ForEach(PawnSize.allCases, id: \.self) { size in
                Text(size == ownSize ? "\(size.displayName) (as printed)" : size.displayName).tag(Optional(size))
            }
        }
    }

    @ViewBuilder private var keywordsField: some View {
        TextField("Keywords", text: $keywords, prompt: Text("dwarf, undead, hammer"))
        Text("Separate keywords with commas. Tagging won't change keywords you've edited.")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder private var placementFields: some View {
        PictureSizeSlider(art: $art)
        Toggle("Print the name", isOn: $art.showsName)
        Text("Drag the art in the preview to place it.")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func start() {
        name = pawn.name
        startingSize = library.creatureSize(ofCustomPawn: pawn.id) ?? .medium
        size = startingSize
        image = library.customImage(of: pawn)
        keywords = pawn.tags.joined(separator: ", ")
        ownSize = library.ownSize(ofPrintedPawn: pawn.id)
        printedSize = ownSize.map { _ in pawn.size }
    }

    private func save() {
        var edit = PawnEdit()
        // Only a changed name: a rename made in Turnkeeper while the form is open must stay.
        if name != pawn.name { edit.name = name }
        if pawn.isCustomCreature, size != startingSize { edit.size = size }
        if printedSize != pawn.size { edit.printedSize = printedSize }
        if figureScale != pawn.figureScale { edit.figureScale = figureScale }
        let tags = PawnTags.parsed(keywords)
        if tags != pawn.tags { edit.tags = tags }
        if hasOwnImage { edit.art = art }
        library.editPawn(pawn.id, edit)
        dismiss()
    }
}
