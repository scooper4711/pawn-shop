import CoreGraphics
import TablesideShared
import Testing
@testable import PawnShopCore

@Suite struct StandardPaperSetupTests {
    @Test func letterIsTheSheetsDefaultPaper() {
        #expect(PaperSetup(paper: .letter) == .letter)
        #expect(PaperSetup.letter.named == .letter)
    }

    @Test func everyPaperHasAQuarterInchMargin() {
        for paper in StandardPaper.allCases {
            let setup = PaperSetup(paper: paper)
            #expect(setup.paperSize == paper.size)
            #expect(setup.imageableRect == CGRect(origin: .zero, size: paper.size).insetBy(dx: 18, dy: 18))
        }
    }

    @Test func aNewSheetStartsOnTheRegionsUsualPaper() {
        #expect(PaperSetup.usual(inRegion: "US") == .letter)
        #expect(PaperSetup.usual(inRegion: "NO") == PaperSetup(paper: .a4))
        #expect(PaperSetup.usual(inRegion: nil) == PaperSetup(paper: .a4))
    }

    @Test func namesAPaperByItsSizeWhateverItsMargin() {
        let a4FromPageSetup = PaperSetup(paperSize: CGSize(width: 595, height: 842),
                                         imageableRect: CGRect(x: 12, y: 12, width: 571, height: 818))
        #expect(a4FromPageSetup.named == .a4)
        #expect(PaperSetup(paperSize: CGSize(width: 300, height: 400), imageableRect: .zero).named == nil)
    }

    @Test func aLandscapePageSetupHasNoName() {
        let landscapeA4 = CGSize(width: StandardPaper.a4.size.height, height: StandardPaper.a4.size.width)
        #expect(PaperSetup(paperSize: landscapeA4, imageableRect: .zero).named == nil)
    }

    @Test func choosingANamedPaperSetsItsSizeAndMargin() {
        var paper = PaperSetup.letter
        paper.named = .a3
        #expect(paper == PaperSetup(paper: .a3))
        paper.named = nil
        #expect(paper == PaperSetup(paper: .a3))
    }
}
