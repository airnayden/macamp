import GRDB

/// What an artist's page says about them, for one profile.
public struct ArtistTotals: Sendable, Equatable {
    public let songs: Int
    public let albums: Int
    public let plays: Int

    public init(songs: Int, albums: Int, plays: Int) {
        self.songs = songs
        self.albums = albums
        self.plays = plays
    }
}

/// The songs an album's page and an artist's page list.
public extension TrackRepository {
    /// The songs of an album `profileId` can see, in the order they are on the record.
    func songs(profileId: Int64, albumId: Int64) async throws -> [TrackRecord] {
        try await songs(
            profileId: profileId,
            where: "track.albumId = ?",
            id: albumId,
            order: """
            COALESCE(track.discNumber, 1), COALESCE(track.trackNumber, 0),
            COALESCE(NULLIF(track.sortTitle, ''), track.filePath), track.id
            """
        )
    }

    /// An artist's songs, the ones the profile plays most first, and songs played equally
    /// often album by album.
    func songs(profileId: Int64, artistId: Int64, limit: Int = 500) async throws -> [TrackRecord] {
        let name = DatabaseCollation.localizedCaseInsensitiveCompare.name
        return try await songs(
            profileId: profileId,
            where: "track.artistId = ?",
            id: artistId,
            order: """
            COALESCE(pts.playCount, 0) DESC, COALESCE(track.albumTitle, '') COLLATE \(name),
            COALESCE(track.discNumber, 1), COALESCE(track.trackNumber, 0),
            COALESCE(NULLIF(track.sortTitle, ''), track.filePath), track.id
            LIMIT \(max(1, limit))
            """
        )
    }

    func artistTotals(profileId: Int64, artistId: Int64) async throws -> ArtistTotals {
        try await dbWriter.read { db in
            let visibility = try LibraryVisibility.predicate(db, profileId: profileId, column: "track.filePath")
            let row = try Row.fetchOne(db, sql: """
            SELECT COUNT(*) AS songs, COUNT(DISTINCT track.albumId) AS albums,
              COALESCE(SUM(pts.playCount), 0) AS plays
            FROM track
            \(ProfileScopedTrack.profileStateLeftJoinSQL)
            WHERE track.artistId = ? AND \(visibility.sql)
              AND \(CueSuppression.notSuppressedSQL(qualifier: "track"))
            """, arguments: StatementArguments([profileId, artistId] + visibility.arguments))
            return ArtistTotals(songs: row?["songs"] ?? 0, albums: row?["albums"] ?? 0, plays: row?["plays"] ?? 0)
        }
    }

    private func songs(
        profileId: Int64,
        where condition: String,
        id: Int64,
        order: String
    ) async throws -> [TrackRecord] {
        try await dbWriter.read { db in
            let visibility = try LibraryVisibility.predicate(db, profileId: profileId, column: "track.filePath")
            return try TrackRecord.fetchAll(db, sql: """
            SELECT track.* FROM track
            \(ProfileScopedTrack.profileStateLeftJoinSQL)
            WHERE \(condition) AND \(visibility.sql)
              AND \(CueSuppression.notSuppressedSQL(qualifier: "track"))
            ORDER BY \(order)
            """, arguments: StatementArguments([profileId, id] + visibility.arguments))
        }
    }
}

public extension TrackRepository {
    /// As many as SQLite is sure to take in one statement.
    static let tracksPerRead = 500

    /// Songs by id, in no particular order. An id the library no longer holds is absent,
    /// and only the first ``tracksPerRead`` are looked up.
    func tracks(ids: [Int64]) async throws -> [TrackRecord] {
        guard !ids.isEmpty else { return [] }
        return try await dbWriter.read { db in
            try TrackRecord.fetchAll(db, keys: Array(ids.prefix(Self.tracksPerRead)))
        }
    }

    /// The songs of these files, by path. Of a file cut into songs by a cue sheet this is
    /// the file as a whole. Only the first ``tracksPerRead`` paths are looked up.
    func tracks(atPaths paths: [String]) async throws -> [String: TrackRecord] {
        guard !paths.isEmpty else { return [:] }
        let found = try await dbWriter.read { db in
            try TrackRecord
                .filter(paths.prefix(Self.tracksPerRead).contains(TrackRecord.Columns.filePath))
                .filter(TrackRecord.Columns.cueStartFrame == TrackRecord.wholeFileCueStartFrame)
                .fetchAll(db)
        }
        return Dictionary(found.map { ($0.filePath, $0) }) { first, _ in first }
    }
}
