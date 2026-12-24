import Foundation

/// A pawn's copyright line as it reads on the face. Paizo's PDFs since 2020 draw their labels twice, a rim and then
/// the letters, so the text found there holds every line twice: "© 2020 Paizo Inc.© 2020 Paizo Inc.", or with the two
/// mixed, "© © 20212021 Paizo Inc. Paizo Inc.".
enum CopyrightLine {
    /// The line in `text`, once and in capitals; nil when there is no © in it.
    static func reading(_ text: String) -> String? {
        guard let sign = text.lastIndex(of: "©") else { return nil }
        let words = text[text.index(after: sign)...].uppercased()
            .replacing(/(\d{4})(?=[A-Z])/) { "\($0.output.1) " }
            .split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = words.first else { return nil }
        // Only a year found twice, "20212021": 2020 is itself the same thing twice.
        let year = first.count == 8 ? String(once(Array(first))) : first
        return (["©", year] + once(Array(words.dropFirst()))).joined(separator: " ")
    }

    /// The first half of a sequence that is the same thing twice; else all of it.
    private static func once<Element: Equatable>(_ sequence: [Element]) -> [Element] {
        let half = sequence.count / 2
        guard half > 0, sequence.count.isMultiple(of: 2), sequence[..<half].elementsEqual(sequence[half...])
        else { return sequence }
        return Array(sequence[..<half])
    }
}
