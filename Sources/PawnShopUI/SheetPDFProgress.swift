import SwiftUI

extension EnvironmentValues {
    /// True while the window's sheet is being made into a PDF for an export or a print.
    @Entry var isMakingPDF = false
}

extension View {
    /// Turns off what opens a form, a dialog or a file browser while a PDF is being made: with one of them open, the
    /// save window that follows never comes, and the export is lost without a word (R5.8).
    func waitsForPDF() -> some View {
        modifier(WaitsForPDF())
    }
}

private struct WaitsForPDF: ViewModifier {
    @Environment(\.isMakingPDF) private var isMakingPDF

    func body(content: Content) -> some View {
        content.disabled(isMakingPDF)
    }
}

/// A sheet being made into a PDF for its window, with the page it is at. Each PDF has one of its own, so a page
/// reported late can't bring back the banner of a PDF that is done.
@MainActor @Observable
final class SheetPDFProgress {
    let pageCount: Int
    var page = 1
    /// True once the PDF takes long enough to say so; most are done before anyone could read it.
    private(set) var isShown = false

    static let patience = Duration.milliseconds(500)

    init(pageCount: Int) {
        self.pageCount = pageCount
    }

    func showWhenSlow() async {
        guard (try? await Task.sleep(for: Self.patience)) != nil else { return }
        isShown = true
    }
}

/// Says which page of the PDF is being made, and cancels it.
struct SheetPDFBanner: View {
    let progress: SheetPDFProgress
    let cancel: () -> Void

    var body: some View {
        // A stack, not a Group: laid over a view, a Group without content is no view, so its task would never run.
        VStack {
            if progress.isShown {
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text("Making the PDF, page \(progress.page) of \(progress.pageCount)")
                        .monospacedDigit()
                        .accessibilityIdentifier("sheetPDFPage")
                    Button("Cancel", action: cancel)
                        .accessibilityIdentifier("sheetPDFCancel")
                }
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                .padding()
            }
        }
        .task(id: ObjectIdentifier(progress)) { await progress.showWhenSlow() }
    }
}
