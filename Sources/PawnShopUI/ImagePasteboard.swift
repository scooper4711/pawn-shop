import CoreGraphics
import Foundation
import PawnShopCore

/// The image on the clipboard, for Add Custom Pawn: image data, as Pluck copies it, or a copied image file.
@MainActor
enum ImagePasteboard {}

#if os(macOS)
import AppKit

extension ImagePasteboard {
    static var hasImage: Bool { NSImage.canInit(with: .general) }

    /// A copied file, which keeps its name for the pawn.
    static var fileURL: URL? {
        (NSPasteboard.general.readObjects(forClasses: [NSURL.self]) as? [URL])?.first
    }

    static var image: CGImage? {
        NSImage(pasteboard: NSPasteboard.general)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
#else
import UniformTypeIdentifiers

extension ImagePasteboard {
    /// The first image the system's paste button handed over, with its name when it is a copied file; nil when none
    /// can be read.
    static func image(from providers: [NSItemProvider]) async -> (image: CGImage, fileName: String?)? {
        for provider in providers {
            guard let image = await data(from: provider).flatMap(PawnLibrary.image(from:)) else { continue }
            let isFile = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
            return (image, isFile ? provider.suggestedName : nil)
        }
        return nil
    }

    private static func data(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier,
                                                completionHandler: resume(continuation))
        }
    }

    /// Built outside the main actor: the provider calls back on its own queue.
    private nonisolated static func resume(
        _ continuation: CheckedContinuation<Data?, Never>
    ) -> @Sendable (Data?, (any Error)?) -> Void {
        { data, _ in continuation.resume(returning: data) }
    }
}
#endif
