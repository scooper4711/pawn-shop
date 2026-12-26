import CoreGraphics
import CoreText
import ArtExtraction
import Foundation
import ImageIO
import PDFKit

public enum PawnSide: Sendable {
    case front, back
}

/// Draws pawns from the library: single faces for thumbnails, and folded strips for printing. It keeps the last
/// few source PDFs and pictures it has opened (`BoundedCache`). It needs only the library's folders, so a
/// renderer can be made for a background thread; each renderer must stay on one thread.
public final class PawnRenderer {
    static let cutLineWidth: CGFloat = 0.3
    static let cutLineGray: CGFloat = 0.55
    static let foldDash: [CGFloat] = [3, 3]
    /// The share of a custom pawn's height given to its name.
    static let nameBandFraction: CGFloat = 0.13
    /// The share of the pawn's width a name may use.
    static let nameWidthFraction: CGFloat = 0.92

    let folders: LibraryFolders
    private let documents = BoundedCache<CGPDFDocument>(countLimit: FigureReader.keptDocuments)
    /// Custom art, tokens' and items' pictures, up to a number of bytes, `keptPictureBytes` unless told otherwise.
    private let images: BoundedCache<CGImage>
    /// The same PDFs opened with PDFKit, which knows where their text is: for tagging and copyright lines.
    private let textDocuments = BoundedCache<PDFDocument>(countLimit: 4)
    /// The copyright lines read from faces, since PDFKit takes a while to find one; nil inside for a face without.
    let copyrightLines = BoundedCache<String?>(countLimit: 4096)
    public static let keptPictureBytes = 100 << 20
    /// Set while a sheet is drawn into a PDF, which must hold only what shows; nil draws straight to the context.
    var flatArt: FlatArt?
    /// The figures of pawns from PDFs.
    private(set) lazy var figures = FigureReader(folders: folders)
    /// The files `make items` builds, which item cards are drawn with (`GeneratedResources`); nil draws them
    /// plainly.
    public var generatedFolder = GeneratedResources.folder {
        didSet {
            cardStyles.removeAll()
            cardPages.removeAll()
        }
    }
    /// How opaque an item's art is behind its card's text, from 0 (none) to 1.
    public var itemArtOpacity = ItemCard.defaultArtOpacity
    /// Whether cards print on their Rexard backgrounds, or plainly to save ink (R8.7).
    public var printsCardBackgrounds = true
    /// How small a card's text may be set to save a card (R8.3.1).
    public var smallestCardTextSize = ItemCard.defaultSmallestTextSize {
        didSet { if smallestCardTextSize != oldValue { cardPages.removeAll() } }
    }
    /// Each game's card style, read from `generatedFolder` once.
    var cardStyles: [Game: ItemCardStyle] = [:]
    /// Each item's cards, laid out once.
    var cardPages: [String: [ItemCardPage]] = [:]

    public init(folders: LibraryFolders, keptPictureBytes: Int = PawnRenderer.keptPictureBytes) {
        self.folders = folders
        images = BoundedCache(countLimit: 256, totalCostLimit: keptPictureBytes) { $0.bytesPerRow * $0.height }
    }

    public convenience init(library: PawnLibrary) {
        self.init(folders: library.folders)
    }

    /// The pawn's outline size, upright.
    public func uprightSize(of pawn: Pawn) -> CGSize {
        switch pawn.art {
        case .pdf(_, let front, _): front.uprightSize.applying(CGAffineTransform(scaleX: pawn.printScale,
                                                                                   y: pawn.printScale))
        case .custom, .token, .card, .picture: pawn.size.outlineSize
        }
    }

    /// Draws a folded strip where `placed` says: the front below the fold, the back above it turned 180°, each
    /// above the blank room left for a base (`SheetSettings.footRoom`). A missing pawn is a gray placeholder.
    public func drawStrip(_ strip: StripPawn, in placed: PlacedStrip, settings: SheetSettings, context: CGContext) {
        let upright = placed.sideways ? CGSize(width: placed.rect.height, height: placed.rect.width) : placed.rect.size
        let room = min(settings.footRoom, upright.height / 2)
        let half = CGRect(x: 0, y: room, width: upright.width, height: upright.height / 2 - room)
        context.saveGState()
        context.concatenate(Self.stripTransform(for: placed))
        switch strip {
        case .found(let pawn):
            drawFace(of: pawn, side: .front, in: half, context: context)
            context.saveGState()
            context.translateBy(x: upright.width, y: upright.height)
            context.rotate(by: .pi)
            drawFace(of: pawn, side: .back, in: half, context: context)
            context.restoreGState()
        case .missing(let label):
            drawPlaceholder(in: CGRect(origin: .zero, size: upright), label: label, context: context)
        }
        drawCutMarks(stripSize: upright, settings: settings, context: context)
        context.restoreGState()
    }

    /// A bitmap of one face, `height` pixels tall; nil when the art can't be drawn.
    public func thumbnail(of pawn: Pawn, side: PawnSide = .front, height: Int) -> CGImage? {
        bitmap(of: pawn, height: height) { context, rect in
            self.drawFace(of: pawn, side: side, in: rect, context: context)
        }
    }

    /// The front face without its printed words, so a model describing it sees only the art, `height` pixels tall
    /// upright. Words that are part of the page are painted out. Art printed on its side, as the words along it
    /// show, is turned to read level.
    public func artImage(of pawn: Pawn, height: Int) -> CGImage? {
        switch pawn.art {
        case .token, .card, .picture: return pictureAlone(of: pawn, height: height)
        case .pdf, .custom: break
        }
        var artOnly = pawn
        if case .custom(var art) = pawn.art {
            art.showsName = false
            artOnly.art = .custom(art)
        }
        let image = bitmap(of: artOnly, height: height) { context, rect in
            self.drawArt(of: artOnly, side: .front, in: rect, context: context)
            if self.figure(of: artOnly, side: .front) == nil {
                self.paintOutText(of: artOnly, in: rect, context: context)
            }
        }
        return image?.rotated(clockwiseQuarterTurns: levelingTurns(of: pawn))
    }

    /// The quarter turns clockwise that make the words printed on an upright PDF pawn's front read level.
    func levelingTurns(of pawn: Pawn) -> Int {
        guard case .pdf(let sourceID, let front, _) = pawn.art,
              let page = textDocument(sourceID)?.page(at: front.pageIndex)
        else { return 0 }
        let direction = NameDirection.readingDirection(on: page, inside: front.rect)
        let upright = front.transform(into: CGRect(origin: .zero, size: front.uprightSize))
        return NameDirection.clockwiseQuarterTurns(toLevel: direction.applying(upright))
    }

    func bitmap(of pawn: Pawn, height: Int, draw: (CGContext, CGRect) -> Void) -> CGImage? {
        let size = uprightSize(of: pawn)
        let width = max(1, Int((CGFloat(height) * size.width / size.height).rounded()))
        guard height > 0, let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                                  bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        draw(context, CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    /// Covers each line of text printed on a PDF pawn's front (its name, copyright and product badge) in white.
    private func paintOutText(of pawn: Pawn, in rect: CGRect, context: CGContext) {
        guard case .pdf(let sourceID, let front, _) = pawn.art,
              let page = textDocument(sourceID)?.page(at: front.pageIndex),
              let lines = page.selection(for: front.rect)?.selectionsByLine()
        else { return }
        context.saveGState()
        context.clip(to: rect)
        context.concatenate(front.transform(into: rect))
        context.setFillColor(gray: 1, alpha: 1)
        for line in lines where NameDirection.isPrintedText(line.string) {
            context.fill(line.bounds(for: page).insetBy(dx: -1, dy: -1))
        }
        context.restoreGState()
    }

    // MARK: Faces

    func drawPDFFace(_ face: PawnFace, sourceID: String, in rect: CGRect, context: CGContext) {
        guard let page = document(sourceID)?.page(at: face.pageIndex + 1) else {
            drawMissingArt(in: rect, context: context)
            return
        }
        context.concatenate(face.transform(into: rect))
        context.drawPDFPage(page)
    }

    /// Where custom art may go: above a printed name when fitting the whole picture, the whole face when filling,
    /// and in between on the way there, so the picture doesn't jump as its size changes (#21).
    public static func artArea(for art: CustomArt, named name: String, in rect: CGRect) -> CGRect {
        guard art.showsName else { return rect }
        let lift = nameBandHeight(for: name, in: rect) * (1 - min(max(art.framing.scale, 0), 1))
        return CGRect(x: rect.minX, y: rect.minY + lift, width: rect.width, height: rect.height - lift)
    }

    /// The face above the band holding the name.
    public static func areaAboveName(_ name: String, in rect: CGRect) -> CGRect {
        let band = nameBandHeight(for: name, in: rect)
        return CGRect(x: rect.minX, y: rect.minY + band, width: rect.width, height: rect.height - band)
    }

    /// The image scaled to cover `rect` (fill) or to fit inside it (fit), placed by `focus` (0…1 on each axis)
    /// within the room it has to move: its overflow, or the free space.
    public static func artRect(for imageSize: CGSize, in rect: CGRect, focus: CGPoint,
                               scaling: ArtScaling) -> CGRect {
        ArtFraming(scale: scaling == .fill ? ArtFraming.fill : ArtFraming.fit, focus: focus)
            .rect(for: imageSize, in: rect)
    }

    /// The name across the foot on a white band: one line if it fits, else two at the same size (the band
    /// grows to hold them), and only then smaller type.
    func drawNameBand(_ name: String, in rect: CGRect, context: CGContext) {
        let layout = Self.nameLayout(for: name, in: rect)
        let leading = layout.fontSize * 1.15
        let block = leading * CGFloat(layout.lines.count)
        let height = Self.nameBandHeight(for: name, in: rect)
        context.setFillColor(gray: 1, alpha: 0.85)
        context.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height))
        // Lines are centered in the band as a block; each baseline sits 80% of the leading below its top.
        let blockTop = rect.minY + (height + block) / 2
        for (index, text) in layout.lines.enumerated() {
            let baseline = blockTop - leading * (CGFloat(index) + 0.8)
            drawLine(text, size: layout.fontSize, at: CGPoint(x: rect.midX, y: baseline), context: context)
        }
    }

    /// The height of the band holding the name: one line's worth, or more when the name wraps.
    public static func nameBandHeight(for name: String, in rect: CGRect) -> CGFloat {
        let lineHeight = rect.height * nameBandFraction
        let layout = nameLayout(for: name, in: rect)
        return max(lineHeight, layout.fontSize * 1.15 * CGFloat(layout.lines.count) + lineHeight * 0.3)
    }

    public static func nameLayout(for name: String, in rect: CGRect) -> NameLayout {
        NameLayout.fit(name.uppercased(), width: rect.width * nameWidthFraction,
                       fontSize: rect.height * nameBandFraction * 0.6)
    }

    /// A placeholder for a pawn's art that isn't there, which an export then names (`UndrawnPawns`).
    func drawMissingArt(in rect: CGRect, label: String = SheetEntry.missingPawn, context: CGContext) {
        flatArt?.artIsMissing()
        drawPlaceholder(in: rect, label: label, context: context)
    }

    func drawPlaceholder(in rect: CGRect, label: String = SheetEntry.missingPawn, context: CGContext) {
        context.setFillColor(gray: 0.9, alpha: 1)
        context.fill(rect)
        let size = NameLayout.fit(label, width: rect.width * Self.nameWidthFraction,
                                  fontSize: min(10, rect.width / 8)).fontSize
        drawLine(label, size: size, at: CGPoint(x: rect.midX, y: rect.midY - size * 0.35), context: context)
    }

    /// One line of text centered on `anchor.x`, with its baseline at `anchor.y`.
    func drawLine(_ text: String, size: CGFloat, at anchor: CGPoint, context: CGContext) {
        let width = NameLayout.textWidth(text, size: size)
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: anchor.x - width / 2, y: anchor.y)
        CTLineDraw(NameLayout.line(text, size: size), context)
    }

    // MARK: Sources

    func document(_ sourceID: String) -> CGPDFDocument? {
        documents.value(for: sourceID) { CGPDFDocument(folders.sourceFile(id: sourceID) as CFURL) }
    }

    func textDocument(_ sourceID: String) -> PDFDocument? {
        textDocuments.value(for: sourceID) { PDFDocument(url: folders.sourceFile(id: sourceID)) }
    }

    func image(_ url: URL) -> CGImage? {
        images.value(for: url.path) {
            CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        }
    }
}
