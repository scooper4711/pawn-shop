import PawnShopCore
import Testing
@testable import PawnShopUI

/// What an import tells of pictures that couldn't be saved (R1.8, #185).
@MainActor @Suite struct ImportSummaryTests {
    private let note = "The pawns were added, but some of their pictures could not be saved: Box.pdf: disk full."

    @Test func anImportWhosePicturesCouldNotBeSavedStillCountsItsPawns() {
        var report = ImportReport(sourceTitle: "Box")
        report.added = 3
        let summary = LibraryModel.summary(of: [report], failures: [], pictureFailures: ["Box.pdf: disk full"])
        #expect(summary == "Added 3 pawns from 1 PDF.\n" + note)
    }

    @Test func readingAgainTellsOnlyOfFailures() {
        #expect(LibraryModel.summaryOfReadingAgain(failures: [], pictureFailures: []) == nil)
        let summary = LibraryModel.summaryOfReadingAgain(failures: ["Deck.pdf: gone"],
                                                         pictureFailures: ["Box.pdf: disk full"])
        #expect(summary == "Could not read again: Deck.pdf: gone.\n" + note)
    }
}
