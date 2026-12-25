import CoreGraphics
import Foundation

/// What a sheet page shows, ready to draw on another thread.
public struct PageDrawing: Sendable {
    public let strips: [PlacedStrip]
    /// What each strip shows (`SheetExporter.contents(of:)`).
    public let contents: [PlacedContent]
    public let settings: SheetSettings

    public init(strips: [PlacedStrip], contents: [PlacedContent], settings: SheetSettings) {
        self.strips = strips
        self.contents = contents
        self.settings = settings
    }
}

/// A whole sheet, ready to be made into a PDF on another thread (`SheetPDFMaker`): it holds what the library knew
/// when the user asked, so the sheet and the library can change meanwhile.
public struct SheetDrawing: Sendable {
    /// A pawn the library doesn't have, by the name the sheet knows.
    struct MissingPawn {
        let id: UUID
        let name: String
    }

    let pages: [PageDrawing]
    let paper: PaperSetup
    /// The pawns that print as placeholders, by their entries' IDs.
    let missing: [UUID: MissingPawn]

    public var pageCount: Int { pages.count }

    /// A PDF of the sheet at 100% scale, one page per layout page, on the sheet's paper. It holds only what the
    /// pages show (`FlatArt`), since it is passed on to other people, and comes with the pawns it couldn't draw.
    /// - Parameters:
    ///   - onPage: Told the number of each page, from 1, before it is drawn.
    ///   - isCancelled: Asked before each strip.
    /// - Returns: nil when it was cancelled; nothing of it is kept.
    func pdf(drawnBy renderer: PawnRenderer, onPage: (Int) -> Void = { _ in },
             isCancelled: () -> Bool = { false }) -> ExportedSheet? {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: paper.paperSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else { return ExportedSheet(data: Data(), undrawn: UndrawnPawns()) }
        let flatArt = FlatArt()
        renderer.flatArt = flatArt
        defer { renderer.flatArt = nil }
        for (index, page) in pages.enumerated() {
            onPage(index + 1)
            context.beginPDFPage(nil)
            for (strip, content) in zip(page.strips, page.contents) {
                guard !isCancelled() else { return nil }
                if case .pawn(.missing) = content, let pawn = missing[strip.entryID] {
                    flatArt.undrawn.add(pawn.name, id: pawn.id)
                }
                renderer.draw(content, in: strip, settings: page.settings, context: context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return ExportedSheet(data: data as Data, undrawn: flatArt.undrawn)
    }
}
