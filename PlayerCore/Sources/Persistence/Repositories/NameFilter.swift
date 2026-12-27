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
        let needle = (text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping // the form tags are stored in
            .localizedLowercase
        guard !needle.isEmpty else { return self }
        return filter(literal: "INSTR(\(column.localizedLowercased), \(needle)) > 0")
    }
}
