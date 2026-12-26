import PawnShopCore
import Testing
@testable import PawnShopUI

/// What an import tells of pictures that couldn't be saved (#185) and of items left out for want of a name (#184;
/// R1.8).
@MainActor @Suite struct ImportSummaryTests {
    private let note = "The pawns were added, but some of their pictures could not be saved: Box.pdf: disk full."

    @Test func anImportWhosePicturesCouldNotBeSavedStillCountsItsPawns() {
        var report = ImportReport(sourceTitle: "Box")
        report.added = 3
        let summary = LibraryModel.summary(of: [report], failures: [], pictureFailures: ["Box.pdf: disk full"])
        #expect(summary == "Added 3 pawns from 1 PDF.\n" + note)
    }

    @Test(arguments: [(1, "1 item was left out because its name could not be read."),
                      (3, "3 items were left out because their names could not be read.")])
    func anImportSaysHowManyItemsHadNoReadableName(unnamed: Int, line: String) {
        var report = ImportReport(sourceTitle: "Deck")
        report.itemArtAdded = 40
        report.unnamedItems = unnamed
        let summary = LibraryModel.summary(of: [report, ImportReport(sourceTitle: "Deck 2")], failures: [])
        #expect(summary.split(separator: "\n").contains(Substring(line)))
    }

    @Test func readingAgainTellsOnlyOfFailures() {
        #expect(LibraryModel.summaryOfReadingAgain(failures: [], pictureFailures: []) == nil)
        let summary = LibraryModel.summaryOfReadingAgain(failures: ["Deck.pdf: gone"],
                                                         pictureFailures: ["Box.pdf: disk full"])
        #expect(summary == "Could not read again: Deck.pdf: gone.\n" + note)
    }
}
