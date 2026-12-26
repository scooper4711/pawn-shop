#if os(iOS)
import AppNotices
import PawnShopCore
import SwiftUI

/// The iPad and iPhone app: sheets are documents in the system's document browser, as on the Mac, sharing one
/// pawn library.
public struct PawnShopApp: App {
    @State private var library = LibraryModel.shared
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        DocumentsFolder.prepareInBackground()
        PawnTaggingModel.shared.tagNewPawns()
    }

    public var body: some Scene {
        DocumentGroup(newDocument: PawnSheetDocument()) { file in
            SheetWindow(document: file.$document, fileURL: file.fileURL,
                        compactTab: .first(for: file.document.sheet))
                .environment(library)
        }
        .commands {
            LibraryCommands(library: library)
            AboutCommands(info: .pawnShop)
        }
        // A suspended app holding the shared library's file open is ended by the system (shared libraries R5.4);
        // back in the foreground, it reads what other apps changed meanwhile.
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: library.close()
            case .active: library.open()
            default: break
            }
        }

        AboutWindow(info: .pawnShop)
    }
}

/// The tabs a narrow screen shows in place of the columns.
enum CompactTab {
    case browse, pages, sheet

    /// The tab a sheet opens on (#186): what is on it, or the library when it is empty.
    static func first(for sheet: PawnSheet) -> CompactTab {
        sheet.entries.isEmpty ? .browse : .sheet
    }
}

/// The Library menu, as a toolbar button: the iPad shows no menu bar without a keyboard.
struct LibraryMenu: View {
    let actions: SheetActions
    let showSettings: () -> Void
    @Environment(LibraryModel.self) private var library
    private let tagging = PawnTaggingModel.shared

    var body: some View {
        Menu {
            Group {
                Button("Import PDF…", systemImage: "doc.badge.plus") { library.chooseAndImportPDFs() }
                Button("Import from Scrollkeeper", systemImage: "books.vertical") { library.importFromScrollkeeper() }
            }
            .disabled(actions.isMakingPDF)
            Button("Tag New Pawns", systemImage: "tag") { tagging.tagNewPawnsReportingProblems() }
                .disabled(!tagging.isOn || tagging.isRunning)
            Divider()
            Button("Review Unnamed Pawns…", systemImage: "questionmark.square") { actions.reviewNames() }
                .disabled(library.pawnsNeedingNames.isEmpty || actions.isMakingPDF)
            Button("Add Custom Pawn…", systemImage: "plus.square") { actions.addCustomPawn() }
                .disabled(actions.isMakingPDF)
            Button("Export PDF…", systemImage: "square.and.arrow.up") { actions.output(.export) }
                .disabled(!actions.canOutput)
            Divider()
            Button("Settings…", systemImage: "gear", action: showSettings)
                .disabled(actions.isMakingPDF)
        } label: {
            Label("Library", systemImage: "books.vertical")
        }
    }
}

extension View {
    /// The file browsers the library asks for on the iPad: pawn PDFs to import, and Scrollkeeper's folder.
    func libraryImporters() -> some View {
        modifier(LibraryImporters())
    }
}

private struct LibraryImporters: ViewModifier {
    @Environment(LibraryModel.self) private var library

    func body(content: Content) -> some View {
        @Bindable var library = library
        content
            .fileImporter(isPresented: $library.isChoosingPDFs, allowedContentTypes: [.pdf, .jpeg, .folder],
                          allowsMultipleSelection: true) { result in
                if case let .success(urls) = result { library.importPDFs(urls) }
            }
            .fileDialogMessage(LibraryModel.importPrompt)
            // Two file importers on one view: only the last one shows, so this one sits on a view of its own.
            .background {
                Color.clear
                    .fileImporter(isPresented: $library.isChoosingScrollkeeperFolder,
                                  allowedContentTypes: [.folder]) { result in
                        if case let .success(folder) = result { library.useScrollkeeperFolder(folder) }
                    }
                    .fileDialogMessage("Choose Scrollkeeper's downloads folder so Pawn Shop can import from it.")
            }
    }
}

/// What the Mac keeps in Settings, with the About screen, in a sheet.
struct PadSettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Tagging") { TaggingSettingsView(tagging: .shared).navigationTitle("Tagging") }
                NavigationLink("Item Cards") { ItemCardSettingsView().navigationTitle("Item Cards") }
                NavigationLink("Sync") { SyncSettingsView().navigationTitle("Sync") }
                // A form scrolls by itself; inside a scroll view it has no height and shows nothing (#165).
                NavigationLink("About Pawn Shop") { AboutView(info: .pawnShop) }
                Section {
                    Link("3D-Printable Pawn Bases", destination: HelpLinks.pawnBases)
                } footer: {
                    Text("Bases to stand your paper pawns in, with instructions, on GitHub.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
#endif
