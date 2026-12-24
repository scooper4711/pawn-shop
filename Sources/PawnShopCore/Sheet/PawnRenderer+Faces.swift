import CoreGraphics
import Foundation

/// Drawing one face of a pawn: its art, and then the name Pawn Shop prints on it.
extension PawnRenderer {
    /// Draws one face of a pawn upright, filling `rect`: its art, then the name Pawn Shop prints on it.
    public func drawFace(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        if let flatArt {
            flatArt.drawFace([pawn, side] as [AnyHashable], in: rect, context: context) { bitmap in
                self.drawArt(of: pawn, side: side, in: rect, context: bitmap)
            }
        } else {
            drawArt(of: pawn, side: side, in: rect, context: context)
        }
        drawName(of: pawn, side: side, in: rect, context: context)
    }

    private func drawArt(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.clip(to: rect)
        switch pawn.art {
        case .pdf:
            drawPDFFace(of: pawn, side: side, in: rect, context: context)
        case .custom(let art):
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(rect)
            drawCustomImage(art, in: Self.artArea(for: art, named: pawn.name, in: rect), mirrored: side == .back,
                            context: context)
        case .token:
            drawToken(of: pawn, side: side, in: rect, context: context)
        case .card:
            drawCard(of: pawn, side: side, in: rect, context: context)
        case .picture:
            drawPicture(of: pawn, side: side, in: rect, context: context)
        }
        context.restoreGState()
    }

    /// The name reads the right way round on both faces. A PDF face has its own unless the sheet gives it one.
    private func drawName(of pawn: Pawn, side: PawnSide, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.clip(to: rect)
        switch pawn.art {
        case .pdf:
            if pawn.sheetPrintsName == true { drawSheetName(of: pawn, side: side, in: rect, context: context) }
        case .custom(let art):
            if art.showsName { drawNameBand(pawn.name, in: rect, context: context) }
        case .token, .card, .picture:
            if pawn.sheetPrintsName ?? true { drawNameBand(pawn.name, in: rect, context: context) }
        }
        context.restoreGState()
    }

    private func drawCustomImage(_ art: CustomArt, in rect: CGRect, mirrored: Bool, context: CGContext) {
        context.saveGState()
        if mirrored {
            context.translateBy(x: rect.midX * 2, y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        if let image = image(folders.custom.appendingPathComponent(art.imageFile)) {
            context.interpolationQuality = .high
            context.draw(image, in: art.framing.rect(for: CGSize(width: image.width, height: image.height), in: rect))
        }
        context.restoreGState()
    }
}
