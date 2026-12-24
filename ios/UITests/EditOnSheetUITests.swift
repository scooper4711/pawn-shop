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
    @MainActor func testTypingOutlastsTheSheetSavingItself() {
        // The sheet's list shows beside the page only in a wide window.
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        app.openSheet()
        XCTAssertTrue(app.staticTexts["Test Goblin"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
        let field = app.textFields["Name"].firstMatch
        var changed = changeSheet(toSay: "1 pawn on 1 page")
        typeName(in: field)
        // A busy Mac may take longer than the save does. The save must find the name typed, so try again after it.
        for copies in 2...3 where Date().timeIntervalSince(changed) > Self.beforeTheSave {
            app.buttons["Cancel"].firstMatch.tap()
            Thread.sleep(until: changed.addingTimeInterval(Self.pastTheSave))
            changed = changeSheet(toSay: "\(copies) pawns on 1 page")
            typeName(in: field)
        }
        XCTAssertLessThan(Date().timeIntervalSince(changed), Self.beforeTheSave, "Typed too late, three times")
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

    /// Adds a copy of the pawn to the sheet, which saves itself some 15 seconds later, and sees it counted. The
    /// library's pawn is the leftmost place the name stands; a double tap on the sheet's own row would add nothing.
    @MainActor private func changeSheet(toSay count: String) -> Date {
        let names = app.staticTexts.matching(identifier: "Test Goblin").allElementsBoundByIndex
        names.min { $0.frame.minX < $1.frame.minX }?.doubleTap()
        let changed = Date()
        XCTAssertTrue(app.staticTexts[count].waitForExistence(timeout: 5), "The sheet doesn't say \(count)")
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
