import AppKit
import SwiftUI
import Testing
@testable import PawnShopUI

/// What opens a form is off while a PDF is made: with a form open, the save window never came (R5.8).
@MainActor
struct WaitsForPDFTests {
    @Test(arguments: [true, false]) func anOpenerIsOffOnlyWhileAPDFIsMade(isMakingPDF: Bool) {
        let seen = Seen()
        let host = NSHostingView(rootView: Opener(seen: seen).waitsForPDF().environment(\.isMakingPDF, isMakingPDF))
        host.layoutSubtreeIfNeeded()
        #expect(seen.isEnabled == !isMakingPDF)
    }

    @Test(arguments: [(true, false, true), (true, true, false), (false, false, false)])
    func aSheetIsExportedOnceAtATime(hasPawns: Bool, isMakingPDF: Bool, canOutput: Bool) {
        let actions = SheetActions(pageSetup: {}, output: { _ in }, addCustomPawn: {}, reviewNames: {},
                                   hasPawns: hasPawns, isMakingPDF: isMakingPDF)
        #expect(actions.canOutput == canOutput)
    }
}

@MainActor
private final class Seen {
    var isEnabled: Bool?
}

/// Stands in for a button that opens a form, and tells whether it could be pressed.
private struct Opener: View {
    let seen: Seen
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        seen.isEnabled = isEnabled
        return Color.clear.frame(width: 10, height: 10)
    }
}
