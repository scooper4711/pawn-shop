import CoreGraphics
import Foundation
import ImageIO

/// The pictures an exported or printed sheet draws its art from, each holding only what shows on the paper.
///
/// A PDF keeps everything drawn into it, also what a clip hides: the rest of a pawn's source page, the part of a
/// photo outside the pawn. So art is drawn into a bitmap first, and only the bitmap goes into the PDF.
final class FlatArt {
    /// Pixels per inch at the printed size: fine enough for the small words printed on a pawn.
    static let faceDensity: CGFloat = 600
    /// An item's art lies faintly behind its card's text, and keeps its transparency, which JPEG can't.
    static let itemArtDensity: CGFloat = 300
    static let jpegQuality = 0.9

    /// One side of a pawn.
    struct Face: Hashable {
        let pawn: Pawn
        let side: PawnSide
    }

    /// What each picture shows; a pawn that is on the sheet five times goes into the PDF once.
    private struct Key: Hashable {
        let art: AnyHashable
        let size: CGSize
    }

    private var pictures: [Key: CGImage] = [:]
    /// The pawns whose art couldn't be drawn, as whoever draws it says (`artIsMissing`).
    var undrawn = UndrawnPawns()
    private var isArtMissing = false

    /// Draws the art of a pawn's face, on white, into `rect` of `context` as one picture.
    func drawFace(_ face: Face, in rect: CGRect, context: CGContext, draw: (CGContext) -> Void) {
        isArtMissing = false
        let picture = picture(of: face, in: rect) {
            Self.bitmap(of: rect, density: Self.faceDensity, isOpaque: true, draw: draw).flatMap(Self.compressed)
        }
        if picture == nil || isArtMissing { undrawn.add(face.pawn.name, id: face.pawn.id) }
        Self.place(picture, in: rect, context: context)
    }

    /// Says that the face being drawn lacks its art, such as a file that isn't on the device.
    func artIsMissing() {
        isArtMissing = true
    }

    /// Draws an item's art, on nothing, into `rect` of `context` as one picture.
    func drawItemArt(_ art: AnyHashable, in rect: CGRect, context: CGContext, draw: (CGContext) -> Void) {
        let picture = picture(of: art, in: rect) {
            Self.bitmap(of: rect, density: Self.itemArtDensity, isOpaque: false, draw: draw)
        }
        Self.place(picture, in: rect, context: context)
    }

    private func picture(of art: AnyHashable, in rect: CGRect, make: () -> CGImage?) -> CGImage? {
        let key = Key(art: art, size: rect.size)
        if let kept = pictures[key] { return kept }
        // The full-size bitmap goes as soon as its picture is made.
        let made = autoreleasepool(invoking: make)
        pictures[key] = made
        return made
    }

    private static func place(_ picture: CGImage?, in rect: CGRect, context: CGContext) {
        guard let picture else { return }
        context.saveGState()
        context.interpolationQuality = .high
        context.draw(picture, in: rect)
        context.restoreGState()
    }

    private static func bitmap(of rect: CGRect, density: CGFloat, isOpaque: Bool,
                               draw: (CGContext) -> Void) -> CGImage? {
        let scale = density / 72
        let width = Int((rect.width * scale).rounded(.up)), height = Int((rect.height * scale).rounded(.up))
        let alpha: CGImageAlphaInfo = isOpaque ? .noneSkipLast : .premultipliedLast
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: alpha.rawValue)
        else { return nil }
        if isOpaque {
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        context.scaleBy(x: CGFloat(width) / rect.width, y: CGFloat(height) / rect.height)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        draw(context)
        return context.makeImage()
    }

    /// The picture as a JPEG, which a PDF holds as it is; the picture itself when that fails.
    private static func compressed(_ picture: CGImage) -> CGImage? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil)
        else { return picture }
        let options = [kCGImageDestinationLossyCompressionQuality: jpegQuality] as CFDictionary
        CGImageDestinationAddImage(destination, picture, options)
        guard CGImageDestinationFinalize(destination), let provider = CGDataProvider(data: data),
              let jpeg = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true,
                                 intent: .defaultIntent)
        else { return picture }
        return jpeg
    }
}
