import XCTest

/// Edit on This Sheet, in a library made for the test with one custom pawn.
final class EditOnSheetUITests: XCTestCase {
    /// The document saves itself some 15 seconds after a change.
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
    @MainActor func testTypingOutlastsTheSheetSavingItself() {
        // The sheet's list shows beside the page only in a wide window.
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        app.openSheet()
        let tile = app.staticTexts["Test Goblin"].firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 15), app.debugDescription)
        tile.doubleTap()
        let changed = Date()
        openEditOnThisSheet()

        let field = app.textFields["Name"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()
        field.typeText("X")
        let typed = field.value as? String
        XCTAssertNotEqual(typed, "Test Goblin", "Nothing was typed")
        XCTAssertLessThan(Date().timeIntervalSince(changed), 12, "Typed too late to be there when the sheet saves")
        while Date().timeIntervalSince(changed) < Self.pastTheSave {
            XCTAssertEqual(field.value as? String, typed, "The form forgot what was typed")
            Thread.sleep(forTimeInterval: 0.5)
        }

        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[typed ?? ""].firstMatch.waitForExistence(timeout: 5),
                      "The sheet's list doesn't show the new name")
    }

    /// From the menu of the pawn's row in the sheet's list, the rightmost place its name stands.
    @MainActor private func openEditOnThisSheet() {
        let names = app.staticTexts.matching(identifier: "Test Goblin")
        XCTAssertTrue(names.element(boundBy: 1).waitForExistence(timeout: 5), "The sheet's list lacks the pawn")
        let row = names.allElementsBoundByIndex.max { $0.frame.minX < $1.frame.minX }
        row?.press(forDuration: 1.2)
        let edit = app.buttons["Edit on This Sheet…"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "The row's menu has no Edit on This Sheet…")
        edit.tap()
    }
}
