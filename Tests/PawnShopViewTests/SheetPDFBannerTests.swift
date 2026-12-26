import AppKit
import SwiftUI
import Testing
@testable import PawnShopUI

/// The banner in a real window, laid over a view when a PDF starts, as in the sheet's window (R5.8). Its timer is a
/// SwiftUI task, which runs only when the view around it is really there.
@MainActor
struct SheetPDFBannerTests {
    @Test func aSlowPDFShowsItsBanner() async throws {
        let output = Output()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 200), styleMask: .borderless, backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SheetStandIn(output: output))
        window.contentView?.layoutSubtreeIfNeeded()
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(200))

        let progress = SheetPDFProgress(pageCount: 17)
        output.progress = progress

        let deadline = ContinuousClock.now + .seconds(10)
        while !progress.isShown, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(progress.isShown)
    }
}

@MainActor @Observable
private final class Output {
    var progress: SheetPDFProgress?
}

private struct SheetStandIn: View {
    let output: Output

    var body: some View {
        Color.clear.overlay(alignment: .bottom) {
            if let progress = output.progress {
                SheetPDFBanner(progress: progress) {}
            } else {
                EmptyView()
            }
        }
    }
}
