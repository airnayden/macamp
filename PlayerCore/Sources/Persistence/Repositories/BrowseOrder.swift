import GRDB

/// The orders the Albums grid can be browsed in.
public enum AlbumBrowseOrder: Sendable, Hashable {
    case title(SortDirection)
    /// By release year, albums of one year always A–Z. An album without a year counts
    /// as the oldest.
    case year(SortDirection)
}

/// Keyset sorts that page in the order a listener reads: case and accents compared the
/// way their language does, not by byte value, where "abba" follows "ZZ Top".
///
/// Each sort comes with the cursor key of a row it has read. The two must agree, or
/// paging skips or repeats rows.
extension KeysetSort {
    static func localized(_ textSQL: String, idColumnSQL: String, direction: SortDirection) -> KeysetSort {
        KeysetSort(
            keyExpressionSQL: "\(textSQL) COLLATE \(DatabaseCollation.localizedCaseInsensitiveCompare.name)",
            idColumnSQL: idColumnSQL,
            direction: direction
        )
    }
}

extension AlbumBrowseOrder {
    private static let latestYear = 9999

    var keysetSort: KeysetSort {
        let id = "\"album\".\"id\""
        let title = "COALESCE(\"album\".\"title\", '')"
        switch self {
        case let .title(direction):
            return .localized(title, idColumnSQL: id, direction: direction)
        case let .year(direction):
            // Newest first counts down from the latest year instead of reversing the
            // whole key, which would list each year's albums Z–A.
            let year = "MIN(MAX(COALESCE(\"album\".\"year\", 0), 0), \(Self.latestYear))"
            let rank = direction == .ascending ? year : "\(Self.latestYear) - \(year)"
            return .localized("(printf('%04d', \(rank)) || \(title))", idColumnSQL: id, direction: .ascending)
        }
    }

    func cursor(after album: AlbumRecord) -> PageCursor<String> {
        let title = album.title ?? ""
        let id = album.id ?? 0
        switch self {
        case .title:
            return PageCursor(key: title, id: id)
        case let .year(direction):
            let year = min(max(album.year ?? 0, 0), Self.latestYear)
            let rank = String(direction == .ascending ? year : Self.latestYear - year)
            return PageCursor(key: String(repeating: "0", count: 4 - rank.count) + rank + title, id: id)
        }
    }
}
