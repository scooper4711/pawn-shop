import XCTest

/// What forms take in: a pasted picture, and a setting typed without Return.
final class FormUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["PAWN_SHOP_LIBRARY"] = FileManager.default.temporaryDirectory
            .appendingPathComponent("FormUITests-\(UUID().uuidString)", isDirectory: true).path
    }

    /// Any button but the system's own may be refused the image without a word (#180).
    @MainActor func testPasteImageShowsTheCopiedPicture() {
        UIPasteboard.general.image = picture()
        openLibraryMenu("Add Custom Pawn…")
        let add = app.buttons["Add Pawn"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(add.isEnabled, "The form already has a picture")
        // iOS ignores a paste button tapped the moment it appears, so a tap can't be slipped in under the user.
        Thread.sleep(forTimeInterval: 1)
        app.buttons["Paste"].firstMatch.tap()
        let isEnabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: add)
        XCTAssertEqual(XCTWaiter().wait(for: [isEnabled], timeout: 10), .completed, app.debugDescription)
        XCTAssertFalse(app.staticTexts["pasteProblem"].exists)
    }

    /// Back took the page away before the field had handed the text on.
    @MainActor func testATaggingModelTypedWithoutReturnIsKept() {
        let typed = "test\(Int.random(in: 1000...9999))"
        openLibraryMenu("Settings…")
        app.buttons["Tagging"].firstMatch.tap()
        let model = app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH 'gemma'")).firstMatch
        XCTAssertTrue(model.waitForExistence(timeout: 5), app.debugDescription)
        model.tap()
        model.typeText(typed)
        // `typeText` can return before its keys arrive.
        let hasArrived = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", typed), object: model)
        XCTAssertEqual(XCTWaiter().wait(for: [hasArrived], timeout: 10), .completed, app.debugDescription)
        app.navigationBars["Tagging"].buttons.firstMatch.tap()
        app.buttons["Tagging"].firstMatch.tap()
        XCTAssertTrue(model.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue((model.value as? String ?? "").contains(typed), "The model's name was lost: \(model.value ?? "")")
    }

    private func openLibraryMenu(_ item: String) {
        app.launch()
        app.openSheet()
        app.buttons["Library"].firstMatch.tap()
        app.buttons[item].firstMatch.tap()
    }

    private func picture() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 200, height: 300)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 300))
        }
    }
}
