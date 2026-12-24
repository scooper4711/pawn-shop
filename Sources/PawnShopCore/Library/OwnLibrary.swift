import ArtExtraction
import CoreGraphics
import Foundation

/// What is Pawn Shop's own about a pawn (R3.6, R2.5b, shared libraries R4.8): for a custom creature's pawn, how its
/// art sits on it and its tags; for a pawn read from a PDF, the size it prints at when the user chose another. A
/// pawn without any, such as a creature made in Turnkeeper, has these defaults.
struct PawnSettings: Codable, Equatable {
    /// Where the image sits (`CustomArt.focus`).
    var focus = CGPoint(x: 0.5, y: 0.5)
    var showsName = true
    var scaling = ArtScaling.fill
    var tags: [String] = []
    var tagModel = ""
    var tagsCorrected = false
    /// The size a pawn read from a PDF prints at, when the user chose one other than its own; nil otherwise.
    /// Saved only when set, so versions before 2.3 read the settings and leave this out when they save them.
    var size: PawnSize?
    /// A custom pawn's picture size on the slider (`CustomArt.scale`); nil while the slider was never used.
    var scale: Double?
    /// How large a pawn cut from a PDF shows its figure (`FigureSize`); nil for as large as printed. Apart from
    /// `scale`, so a creature whose own picture is replaced by art from a PDF doesn't take that picture's size over.
    var figureScale: Double?

    /// The settings with what `pawn` says: its tags, and its art's placement when it is drawn from the user's
    /// image. Art chosen from the library has no placement, so the one here stays.
    func taking(_ pawn: Pawn) -> PawnSettings {
        var settings = self
        if case .custom(let art) = pawn.art {
            settings.focus = art.focus
            settings.showsName = art.showsName
            settings.scaling = art.scaling
            settings.scale = art.scale.map(Double.init)
        }
        settings.tags = pawn.tags
        settings.tagModel = pawn.tagModel
        settings.tagsCorrected = pawn.tagsCorrected
        return settings
    }

    /// The user's image as these settings place it.
    func art(imageFile: String) -> CustomArt {
        CustomArt(imageFile: imageFile, focus: focus, showsName: showsName, scaling: scaling,
                  scale: scale.map { CGFloat($0) })
    }
}

/// What stays Pawn Shop's own beside the shared libraries (shared libraries R3.5): custom pawns' settings, the
/// pawns removed from Pawn Shop only, and the files imported, to recognize them without hashing them.
struct OwnLibrary: Codable, Equatable {
    static let fileName = "pawn-shop.json"
    /// The newest version this app opens. Raise it only for a change an older app would lose something by, as it
    /// drops the fields it doesn't know when it saves: it then refuses the whole library (#147). Versions before 2.3
    /// don't look at the number.
    static let currentVersion = 1

    /// The file's version alone, read before the rest, which a newer app may have changed.
    private struct Header: Decodable {
        var version: Int?
    }

    /// A file imported before, by its path, with its size then and its SHA-256.
    struct ImportedFile: Codable, Equatable {
        var byteCount: Int
        var digest: String
    }

    var version = OwnLibrary.currentVersion
    /// The custom pawns from before they became custom creatures, until they move in (R3.7).
    var customPawns: [Pawn] = []
    /// By the custom creature's ID.
    var pawnSettings: [String: PawnSettings] = [:]
    /// IDs of the pawns the user removed that the other apps keep: hidden in Pawn Shop (R2.5).
    var hidden: Set<UUID> = []
    var importedFiles: [String: ImportedFile] = [:]
    /// Sources moved in that are read again from their original files, by ID, with their paths (R2.16).
    var readAgain: [String: String] = [:]
    /// When the user last changed each custom pawn's settings, by its ID, in seconds since the reference date: of
    /// two devices' changes to one pawn, the later wins (R10.2). A pawn made before changes were timed has none.
    var customPawnsModified: [String: Double] = [:]

    init() {}

    private enum CodingKeys: String, CodingKey {
        case version, customPawns, pawnSettings, hidden, importedFiles, readAgain, customPawnsModified
    }

    /// A file saved before a field existed reads as having none of it.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? OwnLibrary.currentVersion
        customPawns = try container.decodeIfPresent([Pawn].self, forKey: .customPawns) ?? []
        pawnSettings = try container.decodeIfPresent([String: PawnSettings].self, forKey: .pawnSettings) ?? [:]
        hidden = try container.decodeIfPresent(Set<UUID>.self, forKey: .hidden) ?? []
        importedFiles = try container.decodeIfPresent([String: ImportedFile].self, forKey: .importedFiles) ?? [:]
        readAgain = try container.decodeIfPresent([String: String].self, forKey: .readAgain) ?? [:]
        customPawnsModified = try container.decodeIfPresent([String: Double].self, forKey: .customPawnsModified)
            ?? [:]
    }

    /// The library saved in `folder`, or an empty one. One a newer version saved is refused, and left as it is.
    static func read(from folder: URL) throws -> OwnLibrary {
        let file = folder.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: file.path) else { return OwnLibrary() }
        do {
            let data = try Data(contentsOf: file)
            let version = try JSONDecoder().decode(Header.self, from: data).version ?? currentVersion
            guard version <= currentVersion else { throw PawnLibraryError.newerLibrary }
            return try JSONDecoder().decode(OwnLibrary.self, from: data)
        } catch let error as PawnLibraryError {
            throw error
        } catch {
            throw PawnLibraryError.unreadableFile("\(fileName): \(error.localizedDescription)")
        }
    }

    func save(to folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            try encoder.encode(self).write(to: folder.appendingPathComponent(Self.fileName), options: .atomic)
        } catch {
            throw PawnLibraryError.saveFailed("\(Self.fileName): \(error.localizedDescription)")
        }
    }
}
