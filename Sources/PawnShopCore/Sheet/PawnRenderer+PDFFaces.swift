import ArtExtraction
import CoreGraphics
import Foundation
import PDFKit

/// Drawing pawns cut from a PDF (R5.6): the face's figure alone, on white, exactly where and as large as Paizo printed
/// it, or at the size the user chose (R2.5c). The app's own name goes over its foot, as Paizo's label does, when
/// the pawn prints one. Paizo's copyright line stays when the face had one (Stephen, 2026-12-18). A face without a
/// figure of its own is drawn as printed.
extension PawnRenderer {
    /// How tall the copyright line at the foot is, as a fraction of the face.
    static let copyrightFraction: CGFloat = 0.035

    /// Whether the name of a pawn can be left out: false when both of its faces are pictures that hold the name.
    public func canHideName(of pawn: Pawn) -> Bool {
        guard case .pdf = pawn.art else { return true }
        return figure(of: pawn, side: .front) != nil || figure(of: pawn, side: .back) != nil
    }

    /// The size at which the figure of a pawn cut from a PDF reaches the pawn's edge (R2.5c), on the face where that is
    /// later, or the largest size that is kept if that is less. Nil when it has no figure to resize; other art is drawn
    /// as large as it fits.
    public func largestFigureScale(of pawn: Pawn) -> Double? {
        guard case .pdf(_, let front, let back) = pawn.art else { return nil }
        return [(PawnSide.front, front), (.back, back)].compactMap { side, face in
            figure(of: pawn, side: side).map { figure in
                let outline = CGRect(origin: .zero, size: face.uprightSize)
                return figure.bounds.applying(face.transform(into: outline)).largestScale(within: outline)
            }
        }.max().map { min($0, FigureSize.largestKept) }
    }

    /// The figure on one face of a pawn from a PDF; nil when the face has none or its PDF is missing.
    func figure(of pawn: Pawn, side: PawnSide) -> Figure? {
        guard case .pdf(let sourceID, let front, let back) = pawn.art else { return nil }
        return figures.figure(source: sourceID, face: side == .front ? front : back, imageIndex: nil)
    }

    /// Draws a PDF face's figure on white, without its printed words, or the face as printed when it has none.
    func drawPDFArt(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        guard case .pdf(let sourceID, let front, let back) = pawn.art else { return }
        let face = side == .front ? front : back
        guard let figure = figure(of: pawn, side: side) else {
            drawPDFFace(face, sourceID: sourceID, in: rect, context: context)
            return
        }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(rect)
        let place = face.transform(into: rect)
        // At another size the figure keeps its feet where they are, and stays on the pawn.
        let printed = figure.bounds.applying(place)
        let scale = CGFloat(min(pawn.figureScale, printed.largestScale(within: rect)))
        context.translateBy(x: printed.midX, y: printed.minY)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -printed.midX, y: -printed.minY)
        context.concatenate(place)
        figure.draw(in: figure.bounds, context: context)
    }

    /// Draws what is printed over the foot of a PDF face: its name, and the face's own copyright line below it. A pawn
    /// whose face has no name is only called "Unknown …" (R1.10), which isn't printed until the user names it.
    func drawPDFFoot(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        let isClean = figure(of: pawn, side: side) != nil
        // A face drawn as printed has both already, unless the sheet gives it another name.
        guard isClean || pawn.sheetPrintsName == true else { return }
        let notice = copyrightLine(of: pawn, side: side)
        let strip = notice == nil ? 0 : rect.height * Self.copyrightFraction
        let above = CGRect(x: rect.minX, y: rect.minY + strip, width: rect.width, height: rect.height - strip)
        if !isClean {
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: strip))
            drawNameBand(pawn.name, in: above, context: context)
        } else if pawn.sheetPrintsName ?? !pawn.needsName {
            drawRimmedName(pawn.name, in: above, context: context)
        }
        if let notice {
            drawRimmedLine(notice, size: strip * 0.7, at: CGPoint(x: rect.midX, y: rect.minY + strip * 0.3),
                           context: context)
        }
    }

    /// The name at the foot without a band, so the art shows around its letters, its last line at the bottom.
    private func drawRimmedName(_ name: String, in rect: CGRect, context: CGContext) {
        let layout = Self.nameLayout(for: name, in: rect)
        let leading = layout.fontSize * 1.05
        for (index, text) in layout.lines.reversed().enumerated() {
            let baseline = rect.minY + layout.fontSize * 0.25 + leading * CGFloat(index)
            drawRimmedLine(text, size: layout.fontSize, at: CGPoint(x: rect.midX, y: baseline), context: context)
        }
    }

    /// A line of text with a white rim, readable over any art.
    private func drawRimmedLine(_ text: String, size: CGFloat, at anchor: CGPoint, context: CGContext) {
        context.saveGState()
        context.setTextDrawingMode(.stroke)
        context.setStrokeColor(gray: 1, alpha: 1)
        context.setLineWidth(size * 0.3)
        context.setLineJoin(.round)
        drawLine(text, size: size, at: anchor, context: context)
        context.restoreGState()
        drawLine(text, size: size, at: anchor, context: context)
    }

    /// The face's printed copyright line, such as "© 2013 Paizo Publishing, LLC"; nil when it has none, so
    /// nothing claims art Paizo doesn't own.
    func copyrightLine(of pawn: Pawn, side: PawnSide) -> String? {
        guard case .pdf(let sourceID, let front, let back) = pawn.art else { return nil }
        let face = side == .front ? front : back
        return copyrightLines.value(for: "\(sourceID)/\(face.pageIndex)/\(face.rect)") {
            .some(self.readCopyrightLine(on: face, sourceID: sourceID))
        } ?? nil
    }

    private func readCopyrightLine(on face: PawnFace, sourceID: String) -> String? {
        guard let page = textDocument(sourceID)?.page(at: face.pageIndex),
              let lines = page.selection(for: face.rect)?.selectionsByLine()
        else { return nil }
        // From the © on: PDFKit joins what shares a baseline, such as a name or badge printed beside it.
        return lines.compactMap(\.string).lazy.compactMap(CopyrightLine.reading).first
    }
}

private extension CGRect {
    /// How much larger the rectangle can get before it leaves `outline`, growing up and to both sides from the middle
    /// of its foot; 1 when it reaches the edge already.
    func largestScale(within outline: CGRect) -> Double {
        guard width > 0, height > 0 else { return FigureSize.asPrinted }
        let sideways = 2 * min(midX - outline.minX, outline.maxX - midX) / width
        let upward = (outline.maxY - minY) / height
        return max(FigureSize.asPrinted, Double(min(sideways, upward)))
    }
}
