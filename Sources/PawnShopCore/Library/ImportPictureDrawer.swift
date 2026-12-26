import Foundation
import SharedLibraries

/// Draws and saves the pictures of imported pawns off the main thread (#185).
///
/// It has a queue of its own, since the drawing holds its thread for seconds and Apple's picture encoder needs a free
/// one of Swift's shared pool (tabletop-kit#293), and its own connection to the shared library, so that the main
/// thread never waits for it. `PawnLibrary.refresh` reads what it wrote.
public actor ImportPictureDrawer {
    private let queue = DispatchSerialQueue(label: "PawnShop.importPictures", qos: .userInitiated)
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private let folders: LibraryFolders

    public init(folders: LibraryFolders) {
        self.folders = folders
    }

    /// Saves the pictures `PawnLibrary.record` left. The app must be able to read the PDF until this returns. A
    /// picture that can't be drawn or saved is thrown once the others are done.
    public func draw(_ recorded: RecordedImport) throws {
        guard !recorded.pictures.isEmpty else { return }
        let library = try SharedLibrary(folder: folders.shared, app: .pawnShop)
        // An app sent to the background on the iPad must not keep the library's file open.
        defer { library.close() }
        try library.draw(recorded.pictures)
    }
}
