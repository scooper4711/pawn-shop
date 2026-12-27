import CloudKit
import Foundation
import Testing
@testable import PawnShopCore

/// The repo's folder.
private let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent()

/// The record types of one of the repo's schema files: each type's fields with their kinds.
private struct SchemaFile {
    let types: [String: [String: String]]

    init(container: String) throws {
        let file = repository.appending(path: "Resources/CloudKit/\(container).ckdb")
        let schema = try String(contentsOf: file, encoding: .utf8).replacing(#///.*/#, with: "")
        try #require(schema.contains("DEFINE SCHEMA"))
        let found = schema.matches(of: #/RECORD TYPE (\w+) \(([^)]*)\)/#).map { match in
            let fields = match.2.matches(of: #/(\w+)\s+(\w+)/#).map { (String($0.1), String($0.2)) }
            return (String(match.1), Dictionary(fields, uniquingKeysWith: Self.both))
        }
        types = Dictionary(found) { $0.merging($1, uniquingKeysWith: Self.both) }
    }

    /// Two kinds for one name, such as pasted grants, which match nothing the code writes.
    private static func both(_ first: String, _ second: String) -> String { "\(first) and \(second)" }
}

/// The files in `Resources/CloudKit` say what Pawn Shop writes to each iCloud container, to be compared with
/// iCloud's Production database before an upload: a type or field missing there never syncs.
@Suite struct CloudKitSchemaTests {
    /// Sees only the fields the sample sets, so the sample must set every optional field a record gets.
    @Test func theSuitesContainerHoldsWhatTheCoderWrites() throws {
        let sample = OutgoingCustomPawn(id: UUID(), payload: Data("{}".utf8), digest: "", title: "Hero")
        let record = CustomPawnRecordCoder.record(for: sample)
        let written = Dictionary(uniqueKeysWithValues: record.allKeys().map { ($0, Self.kind(of: record[$0])) })
        let schema = try SchemaFile(container: "iCloud.io.github.scooper4711.tableside")
        #expect(schema.types == [record.recordType: written])
    }

    @Test func pawnShopsOwnContainerHoldsNoRecords() throws {
        #expect(try SchemaFile(container: DocumentsFolder.containerIdentifier).types.isEmpty)
    }

    @Test func everyFileThatMakesRecordsIsCoveredHere() throws {
        let sources = repository.appending(path: "Sources")
        let files = try FileManager.default.subpathsOfDirectory(atPath: sources.path).filter { $0.hasSuffix(".swift") }
        let makers = try files.filter { file in
            try String(contentsOf: sources.appending(path: file), encoding: .utf8).contains("CKRecord(recordType:")
        }
        #expect(makers == ["PawnShopCore/Sync/CustomPawnRecordCoder.swift"],
                "A new record type needs a sample in this suite and its fields in Resources/CloudKit.")
    }

    /// The schema language's name for a value's kind.
    private static func kind(of value: Any?) -> String {
        switch value {
        case is String: "STRING"
        case is Data: "BYTES"
        case is Int64: "INT64"
        default: "not a kind this test knows: \(String(describing: value))"
        }
    }
}
