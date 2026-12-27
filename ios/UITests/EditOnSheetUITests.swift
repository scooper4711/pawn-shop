import UIKit
import XCTest

/// Edit on This Sheet, in a library made for the test with one custom pawn.
final class EditOnSheetUITests: XCTestCase {
    /// The document saves itself some 15 seconds after a change.
    private static let beforeTheSave: TimeInterval = 12
    private static let pastTheSave: TimeInterval = 25
    private var app: XCUIApplication!
    private var libraryFolder: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        libraryFolder = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditOnSheetUITests-\(UUID().uuidString)", isDirectory: true)
        try TestLibrary.write(pawnNamed: "Test Goblin", to: libraryFolder)
        app = XCUIApplication()
        app.launchEnvironment["PAWN_SHOP_LIBRARY"] = libraryFolder.path
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        try? FileManager.default.removeItem(at: libraryFolder)
    }

    /// The form was made anew at each save, and forgot what had been typed (#168).
    @MainActor func testTypingOutlastsTheSheetSavingItself() throws {
        try XCTSkipIf(isPhone, """
        On an iPhone, XCTest takes seconds to find each button and types 15 seconds or more after the change, when the \
        sheet has saved. The form hangs on the window on both devices, so the iPad's run covers it.
        """)
        // The sheet's list shows beside the page only in a wide window.
        XCUIDevice.shared.orientation = .landscapeLeft
        let field = app.textFields["Name"].firstMatch
        var changed = changeSheetAndType(in: field)
        noteTry(1, changed: changed)
        // A busy Mac may take longer than the save does. The save must find the name typed, so try once more then.
        if Date().timeIntervalSince(changed) > Self.beforeTheSave {
            Thread.sleep(until: changed.addingTimeInterval(Self.pastTheSave))
            changed = changeSheetAndType(in: field)
            noteTry(2, changed: changed)
        }
        let taken = Date().timeIntervalSince(changed)
        XCTAssertLessThan(taken, Self.beforeTheSave, """
        Typed too late twice, the second time after \(Int(taken)) s. Above 60 s, look in the log for "App animations \
        complete notification not received" (scooper4711/turnkeeper#235)
        """)
        let typed = field.value as? String
        XCTAssertNotEqual(typed, "Test Goblin", "Nothing was typed")
        while Date().timeIntervalSince(changed) < Self.pastTheSave {
            XCTAssertEqual(field.value as? String, typed, "The form forgot what was typed")
            Thread.sleep(forTimeInterval: 0.5)
        }

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[typed ?? ""].firstMatch.waitForExistence(timeout: 5),
                      "The sheet's list doesn't show the new name")
    }

    /// The iPhone has the sheet's list on a tab of its own.
    @MainActor func testEditingFromTheSheetTab() throws {
        try XCTSkipUnless(isPhone, "The iPad shows columns, not tabs")
        app.launch()
        app.openSheet()
        app.staticTexts["Test Goblin"].firstMatch.doubleTap()
        app.tabBars.buttons["Sheet"].tap()
        let options = app.buttons["Options for Test Goblin"].firstMatch
        // The sheet may hold what earlier tests added, above this pawn.
        for _ in 0..<8 where !(options.exists && options.isHittable) { scrollTheSheetsList() }
        let field = app.textFields["Name"].firstMatch
        typeName(in: field)
        let typed = field.value as? String ?? ""
        XCTAssertNotEqual(typed, "Test Goblin", "Nothing was typed")
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[typed].firstMatch.waitForExistence(timeout: 5),
                      "The sheet's list doesn't show the new name")
    }

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// The list is the upper half of the tab.
    @MainActor private func scrollTheSheetsList() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.42))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)))
    }

    /// Leaves the try and its time in the result bundle, where CI reads them for the log: a pass doesn't say otherwise
    /// which try it was.
    @MainActor private func noteTry(_ number: Int, changed: Date) {
        let seconds = Int(Date().timeIntervalSince(changed))
        XCTContext.runActivity(named: "Try \(number): typed \(seconds) s after the change") { _ in }
    }

    /// Starts the app, adds a copy of the pawn to the sheet, which saves itself some 15 seconds later, and types in
    /// Edit on This Sheet. Each try has a launch of its own: typing in a form opened for the second time in one
    /// launch can make XCTest wait 60 seconds at every step after it (scooper4711/turnkeeper#235).
    @MainActor private func changeSheetAndType(in field: XCUIElement) -> Date {
        app.launch()
        app.openSheet()
        XCTAssertTrue(app.staticTexts["Test Goblin"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
        let changed = addCopy()
        typeName(in: field)
        return changed
    }

    /// Double-taps the library's pawn, the leftmost place its name stands, and sees the sheet's count change. A
    /// double tap on the sheet's own row would add nothing.
    @MainActor private func addCopy() -> Date {
        let summary = NSPredicate(format: "label MATCHES %@", "\\d+ pawns? on \\d+ pages?")
        let count = app.staticTexts.matching(summary).firstMatch
        let before = count.exists ? count.label : ""
        let names = app.staticTexts.matching(identifier: "Test Goblin").allElementsBoundByIndex
        names.min { $0.frame.minX < $1.frame.minX }?.doubleTap()
        let changed = Date()
        let rose = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND label != %@", before),
                                             object: count)
        XCTAssertEqual(XCTWaiter().wait(for: [rose], timeout: 5), .completed, "The sheet still says \"\(before)\"")
        return changed
    }

    /// Opens Edit on This Sheet from the … button on the pawn's row in the sheet's list (#163), and types.
    @MainActor private func typeName(in field: XCUIElement) {
        let options = app.buttons["Options for Test Goblin"].firstMatch
        XCTAssertTrue(options.waitForExistence(timeout: 5), "The sheet's list lacks the pawn, or its row the button")
        options.tap()
        let edit = app.buttons["Edit on This Sheet…"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "The button's menu has no Edit on This Sheet…")
        edit.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()
        field.typeText("X")
    }
}
