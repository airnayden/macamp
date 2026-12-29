import Foundation
import GRDB
import Persistence

// LyricsLineSearch — finds the songs that sing a line.
//
// The words are not indexed: saved lyrics are read one after another until enough songs
// have been found. Four thousand songs' worth takes about a fifth of a second, and the
// read stops as soon as its task is cancelled, so typing on costs nothing.
//
// This file MUST NOT import AppKit or UIKit (PlayerCore portability invariant).

/// A song with a line that says what was looked for.
public struct LyricsHit: Sendable, Equatable, Identifiable {
    public let track: TrackRecord
    /// The first line that matches, as written.
    public let line: String
    /// When the line is sung, in seconds; `nil` for lyrics without times.
    public let time: TimeInterval?

    public var id: Int64 {
        track.id ?? 0
    }

    public init(track: TrackRecord, line: String, time: TimeInterval?) {
        self.track = track
        self.line = line
        self.time = time
    }
}

/// What a line of lyrics is compared with: the words looked for, one after another, the
/// last of them perhaps not typed to its end. Case, accents and apostrophes do not count.
struct LyricsPhrase {
    private let words: [String]
    /// What saved lyrics are skimmed for before they are taken apart: the start of the
    /// longest word. Its end stays out, for "dont" is to find "don't".
    let probe: String

    /// `nil` when there is nothing to look for. A single letter would find every song.
    init?(_ text: String) {
        words = text.searchWords
        guard words.joined().count > 1 else { return nil }
        let longest = text.split { !$0.isLetter && !$0.isNumber }.max { $0.count < $1.count } ?? ""
        probe = String(longest.count > 3 ? longest.dropLast(2) : longest)
    }

    func isIn(_ line: String) -> Bool {
        let sung = line.searchWords
        guard let last = words.last, sung.count >= words.count else { return false }
        return (0 ... sung.count - words.count).contains { start in
            sung[start ..< start + words.count - 1].elementsEqual(words.dropLast())
                && sung[start + words.count - 1].hasPrefix(last)
        }
    }
}

public extension LyricsBrowseRepository {
    /// Songs of the profile's library that sing `text`, by title, each with its first line
    /// that does.
    ///
    /// Only songs that are a file of their own: the lines of a song cut out of an album file
    /// are timed from the start of that file.
    func songs(singing text: String, profileId: Int64, limit: Int) async throws -> [LyricsHit] {
        guard let phrase = LyricsPhrase(text), limit > 0 else { return [] }
        return try await writer.read { db in
            let visibility = try LibraryVisibility.predicate(db, profileId: profileId, column: "track.filePath")
            let saved = try Row.fetchCursor(
                db,
                sql: """
                SELECT track.*, lyrics.payloadJson AS savedLyrics
                FROM track
                JOIN lyricsCache lyrics ON lyrics.cacheKey = track.filePath
                WHERE track.availability = ?
                  AND lyrics.source <> ?
                  AND track.cueStartFrame = ?
                  AND \(CueSuppression.notSuppressedSQL(qualifier: "track"))
                  AND \(visibility.sql)
                ORDER BY COALESCE(track.sortTitle, ''), track.id
                """,
                arguments: StatementArguments([
                    Availability.present.rawValue,
                    LyricsCacheSentinel.source,
                    TrackRecord.wholeFileCueStartFrame,
                ] + visibility.arguments)
            )
            var hits: [LyricsHit] = []
            while hits.count < limit, let row = try saved.next() {
                guard let line = Self.firstLine(with: phrase, in: row["savedLyrics"]) else { continue }
                try hits.append(LyricsHit(track: TrackRecord(row: row), line: line.text, time: line.time))
            }
            return hits
        }
    }

    private static func firstLine(with phrase: LyricsPhrase, in saved: String) -> LyricLine? {
        let skim: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
        guard (saved as NSString).range(of: phrase.probe, options: skim).location != NSNotFound,
              let lyrics = try? JSONDecoder().decode(Lyrics.self, from: Data(saved.utf8))
        else { return nil }
        return lyrics.lines.first { phrase.isIn($0.text) }
    }
}
