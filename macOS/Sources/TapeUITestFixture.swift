// TapeUITestFixture — one playlist with every seeded song in it, for the cassette deck.
import Foundation
import GRDB
import Persistence

#if DEBUG
    enum TapeUITestFixture {
        /// Launch-environment switch. Absent ⇒ this file changes nothing.
        static let environmentKey = "UITEST_SEED_TAPE"
        /// Puts the playlist on a cassette of so many minutes, for one with two sides.
        static let minutesKey = "UITEST_TAPE_MINUTES"
        static let playlistName = "Night Shift"

        static func seed(into database: AppDatabase) throws {
            try database.writer.write { db in
                var playlist = PlaylistRecord(
                    name: playlistName,
                    profileId: ProfileRecord.guestID,
                    tapeMinutes: ProcessInfo.processInfo.environment[minutesKey].flatMap(Int.init)
                )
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
