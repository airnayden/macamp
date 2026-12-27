import GRDB

/// Which tracks to read an album's or artist's cover art from.
///
/// One arbitrary row is not enough: that row's file may be gone, or be the one track
/// of the album without an embedded picture, while its neighbours carry it. These
/// return a short, ordered list to try instead.
public extension TrackRepository {
    /// How many files one cover lookup may open. Every one costs a tag read, and an
    /// album with no art at all pays for the whole list.
    static let artworkCandidateLimit = 8

    /// Reachable tracks of an album in playing order, one per file.
    func artworkCandidates(
        albumId: Int64,
        limit: Int = artworkCandidateLimit
    ) async throws -> [TrackRecord] {
        try await artworkCandidates(ownedBy: "albumId", id: albumId, limit: limit)
    }

    /// Reachable tracks by an artist, one per file, taking the opening track of each
    /// album before the second track of any — so a single album without art does not
    /// use up the list.
    func artworkCandidates(
        artistId: Int64,
        limit: Int = artworkCandidateLimit
    ) async throws -> [TrackRecord] {
        try await artworkCandidates(ownedBy: "artistId", id: artistId, limit: limit)
    }

    /// `ownerColumn` is one of the two literals above, never caller input.
    ///
    /// Grouped by `filePath` because every segment of a `.cue` sheet names the same
    /// audio file, which would otherwise be opened once per segment.
    private func artworkCandidates(
        ownedBy ownerColumn: String,
        id: Int64,
        limit: Int
    ) async throws -> [TrackRecord] {
        try await dbWriter.read { db in
            try TrackRecord.fetchAll(db, sql: """
            SELECT track.* FROM track
            WHERE track.id IN (
                SELECT MIN(id) FROM track
                WHERE \(ownerColumn) = ? AND availability = ?
                GROUP BY filePath
            )
            ORDER BY
                ROW_NUMBER() OVER (
                    PARTITION BY track.albumId
                    ORDER BY COALESCE(track.discNumber, 0), COALESCE(track.trackNumber, 0), track.id
                ),
                track.albumId
            LIMIT ?
            """, arguments: [id, Availability.present, max(1, limit)])
        }
    }
}
