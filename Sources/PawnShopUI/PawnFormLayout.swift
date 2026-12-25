import SwiftUI

/// A pawn's preview beside the fields that change it, or above them where they don't fit side by side, as on an iPhone
/// held upright.
struct PawnFormLayout<Preview: View, Fields: View>: View {
    /// The fields' width beside the preview.
    let fieldsWidth: CGFloat
    @ViewBuilder let preview: Preview
    @ViewBuilder let fields: Fields

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 20) {
                preview.frame(width: 200, height: 300)
                Form { fields }.frame(width: fieldsWidth)
            }
            VStack(spacing: 8) {
                preview.frame(height: 180)
                Form { fields }
            }
        }
        .padding()
    }
}

/// A form's buttons side by side, or below each other where the text is too large for that (#176): squeezed into
/// columns, a label broke inside a word. The Mac has no such text sizes, and a form there leaves room for both ways.
struct SideBySideOrStacked<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        #if os(macOS)
        HStack { buttons }
        #else
        ViewThatFits(in: .horizontal) {
            HStack { buttons }
            VStack(alignment: .leading, spacing: 12) { buttons }
                .multilineTextAlignment(.leading)
        }
        #endif
    }
}
