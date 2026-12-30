// LibraryLinks — the artist and the album a song belongs to.
//
// A song names its artist and album in words. The Albums and Artists screens go by the rows
// those words stand for, so whoever writes the words to the library has to set the links
// along with them: the scanner for a file it read, the online lookup for what it found.
import Foundation
import GRDB
import Persistence

/// Finds or makes the artist and album rows, and remembers them for the next song: one read
/// and at most one insert for each, no matter how many songs share it.
struct LibraryLinks {
    /// An album is its title and whose it is, `nil` where nobody is named.
    private struct AlbumKey: Hashable {
        let title: String
        let artistId: Int64?
    }

    private var artists: [String: Int64] = [:]
    private var albums: [AlbumKey: Int64] = [:]

    /// Sets `artistId` and `albumId`, in the same transaction as the songs are written, so
    /// that neither ever points to nothing.
    ///
    /// An album belongs to its album artist where one is named (which keeps a compilation
    /// together), else to the song's artist. A song that names no artist or no album gets no
    /// link: there are no rows called "Unknown".
    mutating func stamp(_ songs: inout [TrackRecord], _ db: Database) throws {
        for index in songs.indices {
            let artistName = Self.nonEmpty(songs[index].artistName)
            if let artistName {
                songs[index].artistId = try artist(named: artistName, db)
            }
            guard let title = Self.nonEmpty(songs[index].albumTitle) else { continue }
            let owner = Self.nonEmpty(songs[index].albumArtist) ?? artistName
            songs[index].albumId = try album(titled: title, of: owner.map { try artist(named: $0, db) }, db)
        }
    }

    private mutating func artist(named name: String, _ db: Database) throws -> Int64 {
        if let known = artists[name] { return known }
        let existing = try ArtistRecord.filter(ArtistRecord.Columns.name == name).fetchOne(db)
        var record = existing ?? ArtistRecord(name: name, sortName: name)
        if existing == nil { try record.insert(db) }
        let id = record.id ?? 0
        artists[name] = id
        return id
    }

    private mutating func album(titled title: String, of artistId: Int64?, _ db: Database) throws -> Int64 {
        let key = AlbumKey(title: title, artistId: artistId)
        if let known = albums[key] { return known }
        let existing = try AlbumRecord
            .filter(AlbumRecord.Columns.title == title)
            .filter(AlbumRecord.Columns.artistId == artistId)
            .fetchOne(db)
        var record = existing ?? AlbumRecord(title: title, sortTitle: title, artistId: artistId)
        if existing == nil { try record.insert(db) }
        let id = record.id ?? 0
        albums[key] = id
        return id
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}
