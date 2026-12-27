// AlbumGridUITestFixture — more albums and artists than one grid page holds, with one
// recognisable pair sorting last.
//
// The Albums grid loads 80 at a time and the Artists grid 100, so whatever sorts last
// here is not loaded when either grid first appears: the case a filter that only looks
// at loaded tiles gets wrong.
import Foundation
import GRDB
import Persistence

#if DEBUG
    enum AlbumGridUITestFixture {
        /// Launch-environment switch. Absent ⇒ this file changes nothing.
        static let environmentKey = "UITEST_SEED_ALBUM_GRID"
        static let fillerCount = 120
        static let lastAlbumTitle = "Zulu Nights"
        static let lastArtistName = "Zulu Quartet"

        static func seed(into database: AppDatabase, directory: URL) throws {
            try database.writer.write { db in
                for index in 1 ... fillerCount {
                    let number = String(format: "%03d", index)
                    try insert(db, album: "Album \(number)", artist: "Artist \(number)", directory: directory)
                }
                try insert(db, album: lastAlbumTitle, artist: lastArtistName, directory: directory)
            }
        }

        private static func insert(_ db: Database, album: String, artist: String, directory: URL) throws {
            var artistRecord = ArtistRecord(name: artist, sortName: artist)
            try artistRecord.insert(db)
            var albumRecord = AlbumRecord(title: album, sortTitle: album, artistId: artistRecord.id)
            try albumRecord.insert(db)
            // A real file: the launch pass deletes tracks whose file is gone.
            let fileURL = directory.appendingPathComponent("\(album).mp3")
            FileManager.default.createFile(atPath: fileURL.path, contents: Data())
            var track = TrackRecord(
                filePath: fileURL.path,
                title: album,
                sortTitle: album.lowercased(),
                artistName: artist,
                duration: 123,
                availability: .present
            )
            track.artistId = artistRecord.id
            track.albumId = albumRecord.id
            track.albumTitle = album
            try track.insert(db)
        }
    }
#endif
