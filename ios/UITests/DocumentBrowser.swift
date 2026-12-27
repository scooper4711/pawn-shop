import UIKit
import XCTest

/// Opening a sheet from the system's document browser, shared by the UI tests (#121).
extension XCUIApplication {
    /// How long a sheet may take to open once asked. Don't lower it: the system's document browser took 9 to 27
    /// seconds on a simulator (measured 2026-12-05, #71), and 15 seconds was too short on a busy CI Mac
    /// (2026-12-24, #153). The wait ends as soon as the sheet is open.
    static let sheetOpening: TimeInterval = 40

    /// Opens a sheet an earlier test made, or else a new one. On a just-reset simulator iPadOS can fail the new
    /// document with "Unable to Import Document" yet make it anyway: it shows in Recents some seconds later. Its
    /// cell is in the accessibility tree before it is drawn, so it is tapped only once it can be hit, and again
    /// if the sheet doesn't open.
    ///
    /// An iPhone on its side starts the app again upright, and is turned back once the sheet is open: on its side, two
    /// buttons are called "Create Document", and a tap may make no sheet. Turning it is not enough, since the list of
    /// recent sheets then covers the button.
    func openSheetFromBrowser() {
        let device = XCUIDevice.shared
        let orientation = device.orientation
        guard UIDevice.current.userInterfaceIdiom == .phone, orientation.isLandscape else {
            openSheetFromBrowserAsHeld()
            return
        }
        terminate()
        device.orientation = .portrait
        launch()
        openSheetFromBrowserAsHeld()
        XCTAssertTrue(buttons["Print"].firstMatch.waitForExistence(timeout: Self.sheetOpening), debugDescription)
        device.orientation = orientation
    }

    private func openSheetFromBrowserAsHeld() {
        let create = buttons["Create Document"]
        guard create.waitForExistence(timeout: 10) else { return }
        let existing = cells.matching(NSPredicate(format: "identifier CONTAINS '.pawnsheet'")).firstMatch
        if existing.waitForExistence(timeout: 3) {
            existing.tap()
            return
        }
        create.tap()
        let failure = alerts["Unable to Import Document"]
        guard failure.waitForExistence(timeout: 5) else { return }
        // Only the just-reset simulator's: a fresh install on an iPad opened its first sheet at once (#71).
        failure.buttons["OK"].tap()
        tapWhenShown(existing)
        if !buttons["Print"].firstMatch.waitForExistence(timeout: Self.sheetOpening) { tapWhenShown(existing) }
    }

    /// Goes back from the open sheet to the document browser, and opens the sheet from Recents. Not by starting the app
    /// again: Recents is empty for a while then, and `openSheetFromBrowser` makes a new sheet (seen on #186).
    func openSheetAgain() {
        navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(buttons["Create Document"].waitForExistence(timeout: 10), debugDescription)
        tapWhenShown(cells.matching(NSPredicate(format: "identifier CONTAINS '.pawnsheet'")).firstMatch)
    }

    /// Taps a Recents cell once the browser draws it: "No Recents" is gone and the cell can be hit.
    private func tapWhenShown(_ cell: XCUIElement) {
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isHittable == true"),
                                              object: cell)
        let emptied = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"),
                                                object: staticTexts["No Recents"])
        _ = XCTWaiter().wait(for: [emptied, shown], timeout: 15)
        XCTAssertTrue(cell.isHittable, "The new sheet never showed in Recents: \(debugDescription)")
        cell.tap()
    }
}
