import Foundation

/// Makes sheets into PDFs off the main thread, one at a time (#160).
///
/// It has a queue of its own, since a sheet being saved waits for the page previews' queue, and each PDF has a
/// renderer of its own, so it shares no open PDF or picture with what is drawn meanwhile: only the library's files,
/// which are written once and then only read.
public final class SheetPDFMaker: Sendable {
    /// Half of what a renderer keeps for the screen. A pawn's back needs its picture again right after the front, so
    /// one photo of 12 megapixels (48 MB) has to fit; with 25 MB it was read twice.
    static let keptPictureBytes = 50 << 20

    private let queue = DispatchQueue(label: "PawnShop.pdf", qos: .userInitiated)
    private let folders: LibraryFolders
    private let prepare: @Sendable (PawnRenderer) -> Void

    /// - Parameter prepare: Sets the user's card settings on a new renderer.
    public init(folders: LibraryFolders, prepare: @escaping @Sendable (PawnRenderer) -> Void = { _ in }) {
        self.folders = folders
        self.prepare = prepare
    }

    /// The sheet's PDF; nil when the task asking was cancelled.
    /// - Parameter onPage: Told the number of each page, from 1, before it is drawn, on the maker's queue.
    public func pdf(of drawing: SheetDrawing,
                    onPage: @escaping @Sendable (Int) -> Void = { _ in }) async -> ExportedSheet? {
        let request = DrawingRequest()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                queue.async { [folders, prepare] in
                    let renderer = PawnRenderer(folders: folders, keptPictureBytes: Self.keptPictureBytes)
                    prepare(renderer)
                    let made = drawing.pdf(drawnBy: renderer, onPage: onPage) { request.isCancelled }
                    continuation.resume(returning: made)
                }
            }
        } onCancel: {
            request.cancel()
        }
    }
}

/// Whether the task waiting for a drawing still wants it, asked from the queue that draws it.
public final class DrawingRequest: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    public init() {}

    public var isCancelled: Bool { lock.withLock { cancelled } }

    public func cancel() { lock.withLock { cancelled = true } }
}
