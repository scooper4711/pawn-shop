import UIKit
import XCTest

/// Renames a pawn from its menu in the library, in a library made for the test with one custom pawn.
final class RenameUITests: XCTestCase {
    private var app: XCUIApplication!
    private var libraryFolder: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        libraryFolder = FileManager.default.temporaryDirectory
            .appendingPathComponent("RenameUITests-\(UUID().uuidString)", isDirectory: true)
        try TestLibrary.write(pawnNamed: "Test Goblin", to: libraryFolder)
        app = XCUIApplication()
        app.launchEnvironment["PAWN_SHOP_LIBRARY"] = libraryFolder.path
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: libraryFolder)
    }

    func testRenamingAPawnFromItsMenu() {
        app.launch()
        app.openSheet()
        let tile = app.staticTexts["Test Goblin"].firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 15), app.debugDescription)
        tile.press(forDuration: 1.2)
        let rename = app.buttons["Edit Pawn…"]
        XCTAssertTrue(rename.waitForExistence(timeout: 5), "The pawn's menu has no Edit Pawn…")
        rename.tap()

        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + "Goblin Archer")
        let confirm = app.buttons["Save"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Edit Pawn has no Save button")
        XCTAssertTrue(confirm.isHittable, "Edit Pawn's Save button isn't on screen")
        confirm.tap()

        XCTAssertTrue(app.staticTexts["Goblin Archer"].firstMatch.waitForExistence(timeout: 5),
                      "The pawn kept its old name")
        XCTAssertFalse(app.staticTexts["Test Goblin"].exists)
    }
}

extension XCUIApplication {
    /// Opens a sheet from the document browser, on its pawns.
    func openSheet() {
        openSheetFromBrowser()
        XCTAssertTrue(buttons["Print"].firstMatch.waitForExistence(timeout: Self.sheetOpening), debugDescription)
        // On an iPhone, a sheet an earlier test put something on opens on its Sheet tab (#186).
        let browse = tabBars.buttons["Browse"]
        if browse.exists { browse.tap() }
        let pawns = buttons["Pawns"].firstMatch
        XCTAssertTrue(pawns.waitForExistence(timeout: 5), debugDescription)
        // A sheet made by an earlier test may open on its items.
        pawns.tap()
    }
}

/// A pawn library on disk, written as Pawn Shop saves one: its index and the custom pawn's art.
enum TestLibrary {
    static func write(pawnNamed name: String, to folder: URL) throws {
        let custom = folder.appendingPathComponent("Custom", isDirectory: true)
        try FileManager.default.createDirectory(at: custom, withIntermediateDirectories: true)
        try art().write(to: custom.appendingPathComponent("art.png"))
        let index: [String: Any] = ["version": 1, "sources": [], "itemArt": [], "pawns": [pawn(named: name)]]
        try JSONSerialization.data(withJSONObject: index)
            .write(to: folder.appendingPathComponent("library.json"))
    }

    private static func pawn(named name: String) -> [String: Any] {
        let art: [String: Any] = ["imageFile": "art.png", "focus": [0.5, 0.5], "showsName": true, "scaling": "fill"]
        return ["id": UUID().uuidString, "name": name, "size": "medium", "appearances": [], "needsName": false,
                "art": ["custom": ["_0": art]], "fingerprint": ["imageDigests": [], "thumbnail": ""]]
    }

    /// A plain green square.
    private static func art() throws -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 60, height: 60)).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 60, height: 60))
        }
        return try XCTUnwrap(image.pngData())
    }
}
