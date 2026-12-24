import PawnShopCore
import SwiftUI

/// The size of the figure on a pawn cut from a PDF (R2.5c): half of Paizo's size at the left, Paizo's in the middle,
/// and at the right as large as the pawn holds.
struct FigureSizeSlider: View {
    @Binding var scale: Double
    let largest: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Slider(value: Binding(get: { FigureSize.position(of: scale, largest: largest) },
                                  set: { scale = FigureSize.scale(at: $0, largest: largest) })) {
                Text("Picture Size")
            } minimumValueLabel: {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
            } maximumValueLabel: {
                Image(systemName: "plus.magnifyingglass")
            }
            .accessibilityIdentifier("Picture Size")
            Button("Size as Printed") { scale = FigureSize.asPrinted }
                .disabled(scale == FigureSize.asPrinted)
                #if os(iOS)
                // In a form row on iOS, a tap fires every button in the row unless each takes only its own taps.
                .buttonStyle(.borderless)
                #endif
        }
    }
}
