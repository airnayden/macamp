import GRDB

/// The orders the song list can be browsed in.
public struct SongOrder: Sendable, Hashable {
    public enum Key: String, Sendable, CaseIterable {
        case title, artist, album, plays, duration
    }

    public var key: Key
    public var direction: SortDirection

    public init(_ key: Key, _ direction: SortDirection = .ascending) {
        self.key = key
        self.direction = direction
    }

    public static let title = SongOrder(.title)

    /// The order a click on `clicked`'s heading leads to: the other way round when it
    /// already sorts the list, and otherwise that heading's natural direction. Nobody
    /// clicks "Plays" to find the songs they never play.
    public func clicking(_ clicked: Key) -> SongOrder {
        guard clicked == key else { return SongOrder(clicked, clicked == .plays ? .descending : .ascending) }
        return SongOrder(key, direction == .ascending ? .descending : .ascending)
    }
}

/// Where a page of songs ended: the sort values of its last row, and that row's id.
///
/// The values are read back from the query itself rather than recomputed in Swift, so
/// they can never disagree with what the database sorted by.
public struct SongCursor: Sendable {
    let values: [DatabaseValue]
    let id: Int64
}

public struct SongPage: Sendable {
    public let songs: [TrackRecord]
    /// `nil` exactly when this is the last page.
    public let nextCursor: SongCursor?

    public init(songs: [TrackRecord], nextCursor: SongCursor?) {
        self.songs = songs
        self.nextCursor = nextCursor
    }
}

/// How many songs a list stands for, and how long they play.
public struct SongTotals: Sendable, Equatable {
    public let count: Int
    public let seconds: Double

    public init(count: Int, seconds: Double) {
        self.count = count
        self.seconds = seconds
    }
}

/// What a song row shows beyond the song's own tags.
public struct SongFacts: Sendable, Equatable {
    /// Plays by one profile.
    public let plays: Int
    public let hasLyrics: Bool

    public init(plays: Int = 0, hasLyrics: Bool = false) {
        self.plays = plays
        self.hasLyrics = hasLyrics
    }
}

// MARK: - SQL

extension SongOrder {
    /// One column of the sort. Every column but the clicked one breaks ties, always in
    /// reading order: an artist's songs follow their albums whichever way artists run.
    struct Column {
        let sql: String
        let direction: SortDirection
    }

    /// An untagged song sorts by its path, ahead of everything that has a title.
    private static let titleSQL = "COALESCE(NULLIF(track.sortTitle, ''), ' ' || track.filePath)"
    private static let ordinalSQL =
        "COALESCE(track.discNumber, 0) * 100000 + COALESCE(track.trackNumber, 0)"

    private static func text(_ column: String) -> String {
        "COALESCE(track.\(column), '') COLLATE \(DatabaseCollation.localizedCaseInsensitiveCompare.name)"
    }

    /// The sort, most significant column first. `track.id` closes it, so the order is
    /// total and a page can resume from any row.
    var columns: [Column] {
        let title = Column(sql: Self.titleSQL, direction: .ascending)
        let album = Column(sql: Self.text("albumTitle"), direction: .ascending)
        let ordinal = Column(sql: Self.ordinalSQL, direction: .ascending)
        switch key {
        case .title:
            return [Column(sql: Self.titleSQL, direction: direction)]
        case .artist:
            return [Column(sql: Self.text("artistName"), direction: direction), album, ordinal]
        case .album:
            return [Column(sql: Self.text("albumTitle"), direction: direction), ordinal]
        case .plays:
            return [Column(sql: "COALESCE(pts.playCount, 0)", direction: direction), title]
        case .duration:
            return [Column(sql: "COALESCE(track.duration, 0)", direction: direction), title]
        }
    }

    var orderSQL: String {
        let terms = columns.map { "\($0.sql) \($0.direction == .ascending ? "ASC" : "DESC")" }
        return (terms + ["track.id ASC"]).joined(separator: ", ")
    }

    /// The rows after `cursor`. Written out column by column because the columns may run
    /// in different directions, which SQLite's row comparison `(a, b) > (?, ?)` cannot say.
    func afterSQL(_ cursor: SongCursor) -> (sql: String, arguments: [any DatabaseValueConvertible]) {
        var alternatives: [String] = []
        var arguments: [any DatabaseValueConvertible] = []
        let columns = columns
        for index in 0 ... columns.count {
            var terms = columns[..<index].map { "\($0.sql) = ?" }
            arguments += cursor.values[..<index].map { $0 as any DatabaseValueConvertible }
            if index < columns.count {
                terms.append("\(columns[index].sql) \(columns[index].direction == .ascending ? ">" : "<") ?")
                arguments.append(cursor.values[index])
            } else {
                terms.append("track.id > ?")
                arguments.append(cursor.id)
            }
            alternatives.append("(\(terms.joined(separator: " AND ")))")
        }
        return ("(\(alternatives.joined(separator: " OR ")))", arguments)
    }
}
