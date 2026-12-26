import Foundation
import PawnShopCore
import TablesideShared

/// Importing PDFs, one at a time with progress (R1.8).
extension LibraryModel {
    /// What Import PDF… asks for.
    static let importPrompt = "Choose Paizo pawn, token, Battle Cards or item deck PDFs, or the folder of an item "
        + "deck sold as pictures, to add to the library."

    /// Imports every pawn, token, Battle Cards and item deck Scrollkeeper downloaded that isn't in the library yet.
    func importFromScrollkeeper() {
        guard let folder = ScrollkeeperFolder().open() else {
            askForScrollkeeperFolder()
            return
        }
        importScrollkeeperDownloads(in: folder)
    }

    /// Remembers the folder the user picked for Scrollkeeper's downloads and imports from it. Access to a folder
    /// chosen on the iPad is held until the app quits, as for a remembered folder (`ScrollkeeperFolder.open()`):
    /// its files are readable only while it is.
    func useScrollkeeperFolder(_ folder: URL) {
        _ = folder.startAccessingSecurityScopedResource()
        do {
            try ScrollkeeperFolder().remember(folder)
        } catch {
            errorMessage = "Remembering Scrollkeeper's folder failed: \(error.localizedDescription)"
        }
        importScrollkeeperDownloads(in: folder)
    }

    private func importScrollkeeperDownloads(in folder: URL) {
        let files = ScrollkeeperScanner.artFiles(in: folder)
        guard !files.isEmpty else {
            let place = FolderName(url: folder)
            importSummary = "No pawn, token, Battle Cards or item deck PDFs were found in Scrollkeeper's downloads "
                + "(\(place.title) · \(place.location))."
            return
        }
        importPDFs(files)
    }

    /// Imports PDFs one at a time, reading each off the main thread. Files and folders chosen on the iPad are
    /// readable only while their access is held, so it is held until the imports are done.
    func importPDFs(_ urls: [URL]) {
        guard !isImporting, let library else { return }
        let accessed = urls.filter { $0.startAccessingSecurityScopedResource() }
        let pending = PawnLibrary.importableFiles(urls).filter { !library.hasImported($0) }
        guard !pending.isEmpty else {
            accessed.forEach { $0.stopAccessingSecurityScopedResource() }
            importSummary = urls.count == 1 ? "That PDF is already in the library."
                                            : "Those PDFs are already in the library."
            return
        }
        Task {
            await runImports(pending)
            accessed.forEach { $0.stopAccessingSecurityScopedResource() }
        }
    }

    /// Reads each PDF and saves its pictures off the main thread; only adding the pawns, which is quick, is done
    /// on it (#185). The import counts as running until its pictures are saved, so no other one starts meanwhile.
    func runImports(_ urls: [URL], isReadingAgain: Bool = false) async {
        var reports: [ImportReport] = []
        var failures: [String] = []
        var pictureFailures: [String] = []
        for (index, url) in urls.enumerated() {
            importProgress = ImportProgress(fileName: url.lastPathComponent, done: index, total: urls.count)
            do {
                let prepared = try await Task.detached { try PawnLibrary.prepareImport(of: url) }.value
                let recorded = try isReadingAgain ? library?.recordReadAgain(prepared) : library?.record(prepared)
                refresh()
                guard let recorded else { continue }
                reports.append(recorded.report)
                await drawPictures(of: recorded).map { pictureFailures.append("\(url.lastPathComponent): \($0)") }
            } catch {
                failures.append("\(url.lastPathComponent): \(error)")
                refresh()
            }
        }
        importProgress = nil
        if isReadingAgain {
            // Nobody asked for this reading, so without a failure it leaves a message that is being shown alone.
            let summary = Self.summaryOfReadingAgain(failures: failures, pictureFailures: pictureFailures)
            if let summary { importSummary = summary }
        } else {
            importSummary = Self.summary(of: reports, failures: failures, pictureFailures: pictureFailures)
        }
        PawnTaggingModel.shared.tagNewPawns()
    }

    /// Saves an import's pictures and reads them back. The pawns are in the library already, so a failure here is
    /// told of on its own.
    private func drawPictures(of recorded: RecordedImport) async -> Error? {
        var failure: Error?
        do { try await pictureDrawer?.draw(recorded) } catch { failure = error }
        readLibraryChanges()
        return failure
    }
}
