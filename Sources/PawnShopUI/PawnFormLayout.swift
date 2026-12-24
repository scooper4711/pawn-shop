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
