import UIKit
import XCTest

/// A sheet on the iPhone, where the library, the pages and the sheet's pawns are tabs under one toolbar.
final class CompactLayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "The iPad shows columns, not tabs")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
        app.openSheet()
    }

    func testTheToolbarOffersTheLibraryMenuAndPrint() {
        XCTAssertTrue(app.buttons["Print"].firstMatch.isHittable, app.debugDescription)
        app.buttons["Library"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Import PDF…"].waitForExistence(timeout: 5), "No Import PDF… in the Library menu")
    }

    func testAnAddedItemShowsOnThePagesAndInTheSheet() {
        let card = "Ablative Armor Plating (Lesser)"
        app.buttons["Items"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[card].waitForExistence(timeout: 10), app.debugDescription)
        app.staticTexts[card].doubleTap()

        app.tabBars.buttons["Pages"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Page 1 of'")).firstMatch
            .waitForExistence(timeout: 10), app.debugDescription)
        keepScreenshot("Pages")

        app.tabBars.buttons["Sheet"].tap()
        XCTAssertTrue(app.staticTexts[card].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["Print"].firstMatch.isEnabled, "Print is off with a card on the sheet")
        keepScreenshot("Sheet")
    }

    /// Somebody who opens a saved sheet wants to see what is on it (#186). While a sheet is open, saving it leaves the
    /// tab alone.
    func testASavedSheetOpensOnItsSheetTab() {
        let card = "Ablative Armor Plating (Lesser)"
        app.buttons["Items"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[card].waitForExistence(timeout: 10), app.debugDescription)
        app.staticTexts[card].doubleTap()
        Thread.sleep(forTimeInterval: 25)
        XCTAssertTrue(app.tabBars.buttons["Browse"].isSelected, "Saving the sheet left the library")

        app.openSheetAgain()
        let sheetTab = app.tabBars.buttons["Sheet"]
        XCTAssertTrue(sheetTab.waitForExistence(timeout: XCUIApplication.sheetOpening), app.debugDescription)
        // Print is off on an empty sheet, so this is the saved one.
        XCTAssertTrue(app.buttons["Print"].firstMatch.isEnabled, "Another sheet opened, not the saved one")
        XCTAssertTrue(sheetTab.isSelected, "The saved sheet opened on another tab")
        XCTAssertTrue(app.staticTexts[card].waitForExistence(timeout: 5), app.debugDescription)
        keepScreenshot("A saved sheet, opened again")
    }

    /// The button was dropped when the document saved itself, some 15 seconds after a change (#173).
    func testTheLibraryMenuOutlastsTheSheetSavingItself() {
        let card = "Ablative Armor Plating (Lesser)"
        app.buttons["Items"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[card].waitForExistence(timeout: 10), app.debugDescription)
        app.staticTexts[card].doubleTap()
        Thread.sleep(forTimeInterval: 25)
        keepScreenshot("After the save")
        app.buttons["Library"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Settings…"].waitForExistence(timeout: 5), "No Settings… in the Library menu")
    }

    private func keepScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
