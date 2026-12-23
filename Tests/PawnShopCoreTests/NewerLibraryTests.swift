import Foundation
import Testing
import ArtExtractionTestSupport
@testable import PawnShopCore

/// Pawn Shop's own library file from a newer version, as after going back from a beta (#147).
@Suite struct NewerLibraryTests {
    let folder = temporaryFolder()

    func write(_ json: String) throws -> URL {
        let file = folder.appendingPathComponent(OwnLibrary.fileName)
        try Data(json.utf8).write(to: file)
        return file
    }

    /// Its settings have a scaling this version doesn't know, so only the version, read first, can say why.
    @Test func isRefusedWithItsReasonAndLeftAsItIs() throws {
        let json = #"{"version":2,"pawnSettings":{"A":{"scaling":"wavy"}},"future":[1]}"#
        let file = try write(json)
        for _ in 1...2 { #expect(throws: PawnLibraryError.newerLibrary) { try PawnLibrary(folder: folder) } }
        #expect(try Data(contentsOf: file) == Data(json.utf8), "updating again finds everything")
        #expect(PawnLibraryError.newerLibrary.description
                == "a newer version of Pawn Shop saved it. Nothing was changed. Update Pawn Shop to open it.")
    }

    @Test(arguments: [#"{"version":1}"#, "{}"])
    func thisVersionsAndOlderFilesOpen(json: String) throws {
        _ = try write(json)
        #expect(try PawnLibrary(folder: folder).pawns.isEmpty)
    }

    /// A file that can't be read for another reason says that, not that a newer version wrote it.
    @Test func aDamagedFileIsUnreadable() throws {
        _ = try write("not json")
        let error = #expect(throws: PawnLibraryError.self) { try PawnLibrary(folder: folder) }
        #expect(error?.description.contains("could not be read") == true)
    }
}
