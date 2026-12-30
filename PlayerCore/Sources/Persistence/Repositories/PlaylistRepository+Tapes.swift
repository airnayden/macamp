import GRDB

/// One place in a playlist: which song stands there and how long it plays. Small enough to
/// hold for a whole playlist, however long it is.
public struct PlaylistEntry: Sendable, Equatable, Identifiable, Decodable, FetchableRecord {
    /// The row that puts the song in the playlist. A song that is in it twice has two.
    public let id: Int64
    public let trackId: Int64
    /// `nil` until the file was measured.
    public let seconds: Double?

    public init(id: Int64, trackId: Int64, seconds: Double?) {
        self.id = id
        self.trackId = trackId
        self.seconds = seconds
    }
}

public extension PlaylistRepository {
    /// How long each playlist of a profile plays, in seconds, by playlist id. A playlist
    /// with no songs is absent.
    func playingTimes(profileId: Int64) async throws -> [Int64: Double] {
        try await dbWriter.read { db in
            let rows = try Row.fetchAll(db, sql: """
            SELECT playlistTrack.playlistId AS id, SUM(COALESCE(track.duration, 0)) AS seconds
            FROM playlistTrack
            JOIN playlist ON playlist.id = playlistTrack.playlistId
            JOIN track ON track.id = playlistTrack.trackId
            WHERE playlist.profileId = ?
            GROUP BY playlistTrack.playlistId
            """, arguments: [profileId])
            return Dictionary(uniqueKeysWithValues: rows.map { ($0["id"], $0["seconds"]) })
        }
    }

    /// Which of a profile's playlists a song is in already.
    func playlistIDs(containing trackId: Int64, profileId: Int64) async throws -> Set<Int64> {
        try await dbWriter.read { db in
            try Int64.fetchSet(db, sql: """
            SELECT playlistTrack.playlistId FROM playlistTrack
            JOIN playlist ON playlist.id = playlistTrack.playlistId
            WHERE playlistTrack.trackId = ? AND playlist.profileId = ?
            """, arguments: [trackId, profileId])
        }
    }

    /// Every song of a playlist in its order, for putting the whole of it in the player.
    func songs(inPlaylist playlistId: Int64) async throws -> [TrackRecord] {
        try await dbWriter.read { db in
            try TrackRecord.fetchAll(db, sql: """
            SELECT track.* FROM playlistTrack
            JOIN track ON track.id = playlistTrack.trackId
            WHERE playlistTrack.playlistId = ?
            ORDER BY playlistTrack.position, playlistTrack.id
            """, arguments: [playlistId])
        }
    }

    /// The places of a playlist in order.
    ///
    /// - Parameters:
    ///   - genre: `nil` for every song, `""` for the ones without a genre.
    ///   - text: keeps the songs with this in their title, artist or album.
    func entries(
        ofPlaylist playlistId: Int64,
        genre: String? = nil,
        containing text: String? = nil
    ) async throws -> [PlaylistEntry] {
        try await dbWriter.read { db in
            var query: SQL = """
            SELECT playlistTrack.id AS id, playlistTrack.trackId AS trackId, track.duration AS seconds
            FROM playlistTrack
            JOIN track ON track.id = playlistTrack.trackId
            WHERE playlistTrack.playlistId = \(playlistId)
            """
            let only = GenreSQL.filter(genre, column: "track.genre")
            query.append(sql: only.sql, arguments: StatementArguments(only.arguments))
            let columns = [TrackRecord.Columns.title, TrackRecord.Columns.artistName, TrackRecord.Columns.albumTitle]
            if let found = NameFilter.condition(text, in: columns) {
                query.append(literal: " AND \(found)")
            }
            query.append(sql: " ORDER BY playlistTrack.position, playlistTrack.id")
            return try SQLRequest<PlaylistEntry>(literal: query).fetchAll(db)
        }
    }

    /// Takes songs off a playlist by their place, so of a song that is in it twice only the
    /// picked one goes.
    func removeEntries(_ ids: [Int64], fromPlaylist playlistId: Int64) async throws {
        _ = try await dbWriter.write { db in
            for chunk in ids.chunks(of: 500) {
                try PlaylistTrackRecord
                    .filter(PlaylistTrackRecord.Columns.playlistId == playlistId)
                    .filter(chunk.contains(PlaylistTrackRecord.Columns.id))
                    .deleteAll(db)
            }
        }
    }

    /// Puts the places of a playlist in a new order. They keep their ids, unlike with
    /// ``reorder(playlistId:orderedTrackIds:)``, so a list on screen knows its rows again.
    ///
    /// - Throws: ``PlaylistMembershipError/changed(id:)`` when songs came or went since
    ///   `ids` were read; nothing is written then.
    func arrangeEntries(_ ids: [Int64], inPlaylist playlistId: Int64) async throws {
        try await dbWriter.write { db in
            let current = try PlaylistTrackRecord
                .filter(PlaylistTrackRecord.Columns.playlistId == playlistId)
                .select(PlaylistTrackRecord.Columns.id, as: Int64.self)
                .fetchSet(db)
            guard current.count == ids.count, current == Set(ids) else {
                throw PlaylistMembershipError.changed(id: playlistId)
            }
            // Two songs may never share a position, not even between two statements. Below
            // zero there is nothing to collide with.
            for start in [-ids.count, 0] {
                let place = try db.makeStatement(sql: "UPDATE playlistTrack SET position = ? WHERE id = ?")
                for (index, id) in ids.enumerated() {
                    try place.execute(arguments: [start + index, id])
                }
            }
        }
    }

    /// - Parameter minutes: `nil` for a tape as long as the playlist.
    func setTape(minutes: Int?, ofPlaylist playlistId: Int64) async throws {
        try await dbWriter.write { db in
            try db.execute(
                sql: "UPDATE playlist SET tapeMinutes = ? WHERE id = ?",
                arguments: [minutes, playlistId]
            )
        }
    }
}

private extension Array {
    /// SQLite takes only so many values in one statement.
    func chunks(of size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0 ..< Swift.min($0 + size, count)]) }
    }
}
