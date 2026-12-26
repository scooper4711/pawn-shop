@testable import PawnShopCore

extension SheetExporter {
    /// The sheet's PDF, made with the exporter's own renderer, before returning.
    func pdf() -> ExportedSheet { pdf(showing: contents(of:)) }

    func pdf(showing contents: ([PlacedStrip]) -> [PlacedContent]) -> ExportedSheet {
        drawing(showing: contents).pdf(drawnBy: renderer)!
    }
}
