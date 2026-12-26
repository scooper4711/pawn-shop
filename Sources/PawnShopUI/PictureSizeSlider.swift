import PawnShopCore
import SwiftUI

/// A custom pawn's picture size (#21): the whole picture at the left, filling the pawn in the middle, and zoomed in
/// to twice that at the right. Moving it keeps the picture where it was dragged to.
struct PictureSizeSlider: View {
    @Binding var art: CustomArt

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Slider(value: Binding(get: { art.framing.scale }, set: { art.setScale($0) }),
                   in: ArtFraming.fit...ArtFraming.maximumScale) {
                Text("Picture Size")
            } minimumValueLabel: {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
            } maximumValueLabel: {
                Image(systemName: "plus.magnifyingglass")
            }
            .accessibilityIdentifier("Picture Size")
            // Side by side: on the Mac the slider's label moves its track, so a button can't sit under a point of it.
            SideBySideOrStacked {
                Button("Fit Whole Picture") { art.setScale(ArtFraming.fit) }
                Button("Fill Pawn") { art.setScale(ArtFraming.fill) }
            }
            .controlSize(.small)
            #if os(iOS)
            // In a form row on iOS, a tap fires every button in the row unless each takes only its own taps.
            .buttonStyle(.borderless)
            #endif
        }
    }
}
