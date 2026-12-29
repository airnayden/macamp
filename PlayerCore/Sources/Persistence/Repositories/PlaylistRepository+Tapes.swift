import GRDB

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
}
