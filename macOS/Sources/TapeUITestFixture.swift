// TapeUITestFixture — one playlist with every seeded song in it, for the cassette deck.
import GRDB
import Persistence

#if DEBUG
    enum TapeUITestFixture {
        /// Launch-environment switch. Absent ⇒ this file changes nothing.
        static let environmentKey = "UITEST_SEED_TAPE"
        static let playlistName = "Night Shift"

        static func seed(into database: AppDatabase) throws {
            try database.writer.write { db in
                var playlist = PlaylistRecord(name: playlistName, profileId: ProfileRecord.guestID)
                try playlist.insert(db)
                guard let playlistId = playlist.id else { return }
                let songs = try TrackRecord.order(TrackRecord.Columns.title).fetchAll(db)
                for (position, song) in songs.enumerated() {
                    guard let trackId = song.id else { continue }
                    var entry = PlaylistTrackRecord(playlistId: playlistId, trackId: trackId, position: position)
                    try entry.insert(db)
                }
            }
        }
    }
#endif
