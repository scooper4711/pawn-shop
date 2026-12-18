import ArtExtraction
import CoreGraphics
import Foundation
import PDFKit

/// A name a sheet gives a pawn (#131). Art from a PDF is drawn from its raw figure, without the words printed
/// on the face, and gets the new name below it; Paizo's copyright line comes back only when the face had one
/// (Stephen, 2026-12-18).
extension PawnRenderer {
    /// How tall the copyright line under a sheet's name is, as a fraction of the face.
    static let copyrightFraction: CGFloat = 0.035

    /// Draws a PDF face as printed, or its raw figure when a sheet prints a name of its own below it.
    func drawPDFFace(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        guard case .pdf(let sourceID, let front, let back) = pawn.art else { return }
        let face = side == .front ? front : back
        if pawn.sheetPrintsName == true, drawFigure(of: face, sourceID: sourceID, in: rect, context: context) { return }
        drawPDFFace(face, sourceID: sourceID, in: rect, context: context)
    }

    /// Draws a PDF face's figure where the page has it, on white and without its printed words; false when the
    /// face has no figure to draw, so the face is drawn as printed.
    func drawFigure(of face: PawnFace, sourceID: String, in rect: CGRect, context: CGContext) -> Bool {
        // Scanning the page and decoding its images takes most of the drawing, so the figure is kept.
        let key = "\(sourceID)|\(face.pageIndex)|\(face.rect)"
        guard let found = sheetFigures.value(for: key, make: { () -> Figure?? in
            document(sourceID)?.page(at: face.pageIndex + 1).map {
                Figure.largest(inside: face.rect, among: PageScanner.images(on: $0))
            }
        }), let figure = found else { return false }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(rect)
        context.saveGState()
        context.concatenate(face.transform(into: rect))
        figure.draw(in: figure.bounds, context: context)
        context.restoreGState()
        return true
    }

    /// The sheet's name in a band across the foot, with the face's copyright line below it when it had one.
    func drawSheetName(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        guard let notice = copyrightLine(of: pawn, side: side) else {
            drawNameBand(pawn.name, in: rect, context: context)
            return
        }
        let strip = rect.height * Self.copyrightFraction
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: strip))
        drawNameBand(pawn.name, in: CGRect(x: rect.minX, y: rect.minY + strip, width: rect.width,
                                           height: rect.height - strip), context: context)
        drawLine(notice, size: strip * 0.7, at: CGPoint(x: rect.midX, y: rect.minY + strip * 0.3), context: context)
    }

    /// The face's printed copyright line, such as "© 2013 Paizo Publishing, LLC"; nil when it has none, so
    /// nothing claims art Paizo doesn't own.
    func copyrightLine(of pawn: Pawn, side: PawnSide) -> String? {
        guard case .pdf(let sourceID, let front, let back) = pawn.art else { return nil }
        let face = side == .front ? front : back
        guard let page = textDocument(sourceID)?.page(at: face.pageIndex),
              let lines = page.selection(for: face.rect)?.selectionsByLine()
        else { return nil }
        // From the © on: PDFKit joins what shares a baseline, such as a name or badge printed beside it.
        return lines.compactMap(\.string)
            .compactMap { line in line.firstIndex(of: "©").map { String(line[$0...]) } }
            .first?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}
