import XCTest

/// A new sheet in both orientations: the library, the page and the inspector, and the Library menu. Each test
/// keeps a screenshot in the test results.
final class LayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func testSheetInLandscape() {
        showNewSheet(.landscapeLeft)
    }

    func testSheetInPortrait() {
        showNewSheet(.portrait)
    }

    func testLibraryMenuOffersImportAndSettings() {
        showNewSheet(.landscapeLeft)
        app.buttons["Library"].firstMatch.tap()
        for action in ["Import PDF…", "Import from Scrollkeeper", "Add Custom Pawn…", "Settings…"] {
            XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 5), "No \(action) in the Library menu")
        }
        keepScreenshot("Library menu")
    }

    /// The page showed only its title while its form sat in a scroll view (#165).
    func testAboutShowsTheVersionAndPaizosNotice() {
        showNewSheet(.landscapeLeft)
        app.buttons["Library"].firstMatch.tap()
        app.buttons["Settings…"].firstMatch.tap()
        app.buttons["About Pawn Shop"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["aboutVersion"].waitForExistence(timeout: 5), app.debugDescription)
        let notice = "Pathfinder and Starfinder are registered trademarks and copyrights of Paizo Inc."
        XCTAssertTrue(app.staticTexts[notice].exists, app.debugDescription)
        keepScreenshot("About")
    }

    func testItemsCanBeAddedToTheSheet() {
        showNewSheet(.landscapeLeft)
        app.buttons["Items"].firstMatch.tap()
        let search = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), app.debugDescription)
        let card = app.staticTexts["Ablative Armor Plating (Lesser)"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), app.debugDescription)
        card.doubleTap()
        // The page with the card replaces the empty sheet's hint.
        XCTAssertTrue(app.staticTexts["Empty Sheet"].waitForNonExistence(timeout: 10), app.debugDescription)
        keepScreenshot("Items")
    }

    /// On the iPhone the button was dropped when the document saved itself, some 15 seconds after a change (#173). The
    /// columns keep it on the bar's leading side, so this sees that it stays there.
    func testTheLibraryMenuOutlastsTheSheetSavingItself() {
        showNewSheet(.landscapeLeft)
        app.buttons["Items"].firstMatch.tap()
        let card = app.staticTexts["Ablative Armor Plating (Lesser)"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), app.debugDescription)
        card.doubleTap()
        XCTAssertTrue(app.staticTexts["Empty Sheet"].waitForNonExistence(timeout: 10), app.debugDescription)
        Thread.sleep(forTimeInterval: 25)
        keepScreenshot("After the save")
        app.buttons["Library"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Settings…"].waitForExistence(timeout: 5), "No Settings… in the Library menu")
    }

    /// Items opens with no filter, so a search for a piece of equipment finds it at once (#125).
    func testASearchFindsEquipmentAtOnce() {
        showNewSheet(.landscapeLeft)
        app.buttons["Items"].firstMatch.tap()
        let search = app.textFields["Search names, traits and books"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), app.debugDescription)
        search.tap()
        search.typeText("choker of elocution")
        XCTAssertTrue(app.staticTexts["Choker of Elocution"].waitForExistence(timeout: 10), app.debugDescription)
        keepScreenshot("Items search")
        XCTAssertFalse(app.buttons["clearHiddenByFilters"].exists, app.debugDescription)
    }

    /// A filter says how many results it hides, and Clear Filters beside that brings them back (R8.1).
    func testAFilterSaysWhatItHidesAndClears() {
        showNewSheet(.landscapeLeft)
        app.buttons["Items"].firstMatch.tap()
        let search = app.textFields["Search names, traits and books"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), app.debugDescription)
        search.tap()
        search.typeText("choker of elocution")
        let choker = app.staticTexts["Choker of Elocution"]
        XCTAssertTrue(choker.waitForExistence(timeout: 10), app.debugDescription)
        let filter = app.buttons["Filter"].firstMatch
        XCTAssertEqual(filter.value as? String, "Off", app.debugDescription)
        filter.tap()
        let consumables = app.buttons["Consumables"].firstMatch
        XCTAssertTrue(consumables.waitForExistence(timeout: 5), app.debugDescription)
        consumables.tap()
        XCTAssertTrue(app.staticTexts["2 hidden by filters"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(choker.exists, app.debugDescription)
        XCTAssertEqual(filter.value as? String, "On", app.debugDescription)
        keepScreenshot("Items hidden by filters")
        app.buttons["clearHiddenByFilters"].tap()
        XCTAssertTrue(choker.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["clearHiddenByFilters"].waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(filter.value as? String, "Off", app.debugDescription)
        keepScreenshot("Items filters cleared")
    }

    func testItemPreviewOpensFromTheContextMenu() {
        showNewSheet(.landscapeLeft)
        app.buttons["Items"].firstMatch.tap()
        let card = app.staticTexts["Ablative Armor Plating (Lesser)"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), app.debugDescription)
        card.press(forDuration: 1)
        let preview = app.buttons["Preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5), app.debugDescription)
        preview.tap()
        XCTAssertTrue(app.otherElements["Item Preview"].waitForExistence(timeout: 5), app.debugDescription)
        keepScreenshot("Item preview")
    }

    private func showNewSheet(_ orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        app.launch()
        createDocument()
        XCTAssertTrue(app.buttons["Pawns"].firstMatch.waitForExistence(timeout: XCUIApplication.sheetOpening),
                      app.debugDescription)
        XCTAssertTrue(app.buttons["Print"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        keepScreenshot("New sheet, \(orientation == .portrait ? "portrait" : "landscape")")
    }

    /// The document browser comes first: a sheet an earlier test made opens, or else a new one. In the simulator a
    /// new document sometimes fails with "Unable to Import Document"; the test then opens one that was made.
    private func createDocument() {
        app.openSheetFromBrowser()
    }

    private func keepScreenshot(_ name: String) {
        // Let a rotation finish first. The screen's screenshot, unlike the app's, isn't cropped to portrait.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
