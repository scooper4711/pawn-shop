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
        guard let year = words.first else { return nil }
        let holder = Array(words.dropFirst())
        // Mixed: the year reads twice in a row, as "20212021", and so do the words after it.
        guard year.count == 8, year.prefix(4) == year.suffix(4) else {
            return (["©", year] + holder).joined(separator: " ")
        }
        return (["©", String(year.prefix(4))] + once(holder)).joined(separator: " ")
    }

    /// The first half of words that are the same ones twice; else all of them.
    private static func once(_ words: [String]) -> [String] {
        let half = words.count / 2
        guard words.count.isMultiple(of: 2), words[..<half] == words[half...] else { return words }
        return Array(words[..<half])
    }
}
