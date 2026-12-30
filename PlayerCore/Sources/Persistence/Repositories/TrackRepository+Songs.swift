import GRDB

/// What the song list reads. A protocol so its view model is tested without a database.
public protocol SongListReading: Sendable {
    /// - Parameter genre: `nil` for every song, `""` for the ones without a genre.
    func songs(profileId: Int64, genre: String?, order: SongOrder, after cursor: SongCursor?, limit: Int)
        async throws -> SongPage
    func songTotals(profileId: Int64, genre: String?) async throws -> SongTotals
    func songFacts(profileId: Int64, trackIds: [Int64]) async throws -> [Int64: SongFacts]
}

extension TrackRepository: SongListReading {
    /// One page of the songs `profileId` can see, sorted over the whole library.
    public func songs(
        profileId: Int64,
        genre: String?,
        order: SongOrder,
        after cursor: SongCursor? = nil,
        limit: Int
    ) async throws -> SongPage {
        let limit = max(1, limit)
        return try await dbWriter.read { db in
            var filter = try Self.songFilter(db, profileId: profileId, genre: genre)
            if let cursor {
                let after = order.afterSQL(cursor)
                filter.sql += " AND \(after.sql)"
                filter.arguments += after.arguments
            }
            let keys = order.columns.indices.map { "songKey\($0)" }
            let keySQL = zip(order.columns, keys).map { "\($0.sql) AS \($1)" }.joined(separator: ", ")
            let rows = try Row.fetchAll(db, sql: """
            SELECT track.*, \(keySQL) FROM track
            \(ProfileScopedTrack.profileStateLeftJoinSQL)
            WHERE \(filter.sql)
            ORDER BY \(order.orderSQL)
            LIMIT ?
            """, arguments: StatementArguments([profileId] + filter.arguments + [limit + 1]))
            let kept = rows.prefix(limit)
            let songs = try kept.map { try TrackRecord(row: $0) }
            guard rows.count > limit, let last = kept.last, let id = songs.last?.id else {
                return SongPage(songs: songs, nextCursor: nil)
            }
            return SongPage(songs: songs, nextCursor: SongCursor(values: keys.map { last[$0] }, id: id))
        }
    }

    public func songTotals(profileId: Int64, genre: String?) async throws -> SongTotals {
        try await dbWriter.read { db in
            let filter = try Self.songFilter(db, profileId: profileId, genre: genre)
            return try Self.totals(db, where: filter.sql, arguments: filter.arguments)
        }
    }

    /// The totals of a folder, everything beneath it included.
    public func songTotals(rootPath: String) async throws -> SongTotals {
        try await dbWriter.read { db in
            try Self.totals(
                db,
                where: "track.filePath LIKE ? ESCAPE '\\' AND \(CueSuppression.notSuppressedSQL(qualifier: "track"))",
                arguments: [Self.likePrefixPattern(forRoot: rootPath)]
            )
        }
    }

    /// Plays, lyrics and tempo for the given songs. An id the library no longer holds is absent.
    public func songFacts(profileId: Int64, trackIds: [Int64]) async throws -> [Int64: SongFacts] {
        let ids = Array(Set(trackIds))
        guard !ids.isEmpty else { return [:] }
        return try await dbWriter.read { db in
            var facts: [Int64: SongFacts] = [:]
            facts.reserveCapacity(ids.count)
            for start in stride(from: 0, to: ids.count, by: Self.factsChunkSize) {
                let chunk = Array(ids[start ..< min(start + Self.factsChunkSize, ids.count)])
                let marks = Array(repeating: "?", count: chunk.count).joined(separator: ", ")
                let bindings: [any DatabaseValueConvertible] = [Self.noLyricsSource, profileId] + chunk
                let rows = try Row.fetchAll(db, sql: """
                SELECT track.id AS id, COALESCE(pts.playCount, 0) AS plays,
                  EXISTS (
                    SELECT 1 FROM lyricsCache lc
                    WHERE lc.cacheKey = track.filePath AND lc.source <> ?
                  ) AS hasLyrics,
                  (SELECT feature.bpm FROM trackAudioFeature feature WHERE feature.trackId = track.id) AS bpm
                FROM track
                \(ProfileScopedTrack.profileStateLeftJoinSQL)
                WHERE track.id IN (\(marks))
                """, arguments: StatementArguments(bindings))
                for row in rows {
                    facts[row["id"]] = SongFacts(plays: row["plays"], hasLyrics: row["hasLyrics"], bpm: row["bpm"])
                }
            }
            return facts
        }
    }
}

/// Narrows a query to one genre.
enum GenreSQL {
    /// - Parameter genre: `nil` for no narrowing, `""` for songs without a genre.
    /// - Returns: a condition that starts with ` AND `, or nothing.
    static func filter(
        _ genre: String?,
        column: String
    ) -> (sql: String, arguments: [any DatabaseValueConvertible]) {
        guard let genre else { return ("", []) }
        if genre.isEmpty { return (" AND (\(column) IS NULL OR \(column) = '')", []) }
        return (" AND \(column) = ? COLLATE NOCASE", [genre])
    }
}

private extension TrackRepository {
    /// Well below SQLite's oldest limit of 999 bound values in one statement.
    static let factsChunkSize = 500

    /// What the lyrics cache writes for "looked, found nothing" (`LyricsCacheSentinel`,
    /// in a module that builds on this one).
    static let noLyricsSource = "none"

    static func songFilter(
        _ db: Database,
        profileId: Int64,
        genre: String?
    ) throws -> (sql: String, arguments: [any DatabaseValueConvertible]) {
        let visibility = try LibraryVisibility.predicate(db, profileId: profileId, column: "track.filePath")
        let genreFilter = GenreSQL.filter(genre, column: "track.genre")
        return (
            "\(visibility.sql) AND \(CueSuppression.notSuppressedSQL(qualifier: "track"))\(genreFilter.sql)",
            visibility.arguments + genreFilter.arguments
        )
    }

    static func totals(
        _ db: Database,
        where condition: String,
        arguments: [any DatabaseValueConvertible]
    ) throws -> SongTotals {
        let row = try Row.fetchOne(
            db,
            sql: "SELECT COUNT(*) AS songs, TOTAL(track.duration) AS seconds FROM track WHERE \(condition)",
            arguments: StatementArguments(arguments)
        )
        return SongTotals(count: row?["songs"] ?? 0, seconds: row?["seconds"] ?? 0)
    }
}
