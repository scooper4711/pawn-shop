import PawnShopCore
import SwiftUI

/// A sheet made into a PDF, ready for the print panel or the file dialog.
struct ReadyOutput {
    let kind: OutputKind
    let pdf: ExportedSheet
    let paper: PaperSetup
}

extension View {
    /// Asks whether to go on with an output some of whose pawns couldn't be drawn (R5.7); nil asks nothing.
    func asksAboutUndrawnPawns(in output: Binding<ReadyOutput?>, goOn: @escaping (ReadyOutput) -> Void) -> some View {
        modifier(UndrawnPawnsQuestion(output: output, goOn: goOn))
    }
}

private struct UndrawnPawnsQuestion: ViewModifier {
    @Binding var output: ReadyOutput?
    let goOn: (ReadyOutput) -> Void

    func body(content: Content) -> some View {
        content.alert("Some Pawns Can't Be Drawn", isPresented: isAsked, presenting: output) { output in
            Button(output.kind == .export ? "Export Anyway" : "Print Anyway") { goOn(output) }
                .accessibilityIdentifier("undrawnPawnsGoOn")
            Button("Cancel", role: .cancel) {}
                .accessibilityIdentifier("undrawnPawnsCancel")
        } message: { output in
            Text(output.pdf.undrawn.explanation)
                .accessibilityIdentifier("undrawnPawnsExplanation")
        }
    }

    private var isAsked: Binding<Bool> {
        Binding(get: { output != nil }, set: { if !$0 { output = nil } })
    }
}
