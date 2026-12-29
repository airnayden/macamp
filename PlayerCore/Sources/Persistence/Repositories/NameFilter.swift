import Foundation
import GRDB

extension QueryInterfaceRequest {
    /// Keeps the rows whose `column` contains `text`, ignoring case. A `nil` or blank
    /// `text` keeps every row.
    ///
    /// Not `LIKE`: SQLite folds case for ASCII only, so it would never match "Щурците"
    /// to "щурците". Both sides go through Foundation's lowercasing instead, which
    /// GRDB registers on every connection.
    func containing(_ text: String?, in column: Column) -> Self {
        guard let condition = NameFilter.condition(text, in: [column]) else { return self }
        return filter(literal: condition)
    }
}

enum NameFilter {
    /// What a row has to meet to contain `text` in one of `columns`, or `nil` when every
    /// row will do.
    static func condition(_ text: String?, in columns: [Column]) -> SQL? {
        let needle = (text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping // the form tags are stored in
            .localizedLowercase
        guard !needle.isEmpty else { return nil }
        let any = columns.map { column -> SQL in "INSTR(\(column.localizedLowercased), \(needle)) > 0" }
        return "(\(any.joined(separator: " OR ")))"
    }
}
