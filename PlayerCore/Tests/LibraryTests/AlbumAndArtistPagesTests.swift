import Foundation
import GRDB
import Persistence
import Testing

/// The songs an album's page and an artist's page list.
@Suite("AlbumAndArtistPagesTests")
struct AlbumAndArtistPagesTests {
    private let database: AppDatabase
    private let artist: Int64
    private let album: Int64

    init() throws {
        database = try AppDatabase.makeEmpty()
        artist = try #require(ArtistRepository(database).insert(ArtistRecord(name: "Vera", sortName: "Vera")).id)
        album = try #require(AlbumRepository(database).insert(AlbumRecord(title: "Neon", artistId: artist)).id)
    }

    @Test("an album's songs run disc by disc, track by track")
    func recordOrder() async throws {
        try add("Second side", disc: 2, track: 1)
        try add("Closer", disc: 1, track: 2)
        try add("Opener", track: 1)
        let songs = try await TrackRepository(database).songs(profileId: 1, albumId: album)
        #expect(songs.map(\.title) == ["Opener", "Closer", "Second side"])
    }

    @Test("an artist's songs start with the most played, whether or not they are on an album")
    func artistOrder() async throws {
        try add("Opener", track: 1)
        try add("Closer", track: 2)
        let single = try add("Single", isOnAlbum: false)
        try play(single, times: 3)
        let repository = TrackRepository(database)
        #expect(try await repository.songs(profileId: 1, artistId: artist).map(\.title) == [
            "Single", "Opener", "Closer",
        ])
        #expect(try await repository.songs(profileId: 1, artistId: artist, limit: 1).map(\.title) == ["Single"])
        #expect(try await repository.artistTotals(profileId: 1, artistId: artist)
            == ArtistTotals(songs: 3, albums: 1, plays: 3))
    }

    @Test("an artist nobody has heard of has nothing")
    func unknownArtist() async throws {
        let repository = TrackRepository(database)
        #expect(try await repository.songs(profileId: 1, artistId: 99).isEmpty)
        #expect(try await repository.artistTotals(profileId: 1, artistId: 99)
            == ArtistTotals(songs: 0, albums: 0, plays: 0))
    }

    @Test("albums narrow to a genre, and to songs without one")
    func genreFilter() throws {
        try add("Opener", genre: "Synthwave")
        let plain = try #require(try AlbumRepository(database).insert(AlbumRecord(title: "Plain")).id)
        var untagged = TrackRecord(filePath: "/plain.mp3", availability: .present)
        untagged.albumId = plain
        try TrackRepository(database).insert(untagged)
        func titles(_ genre: String?) throws -> [String?] {
            try AlbumRepository(database).albumsWithTrackCounts(profileId: 1, genre: genre).items.map(\.album.title)
        }
        #expect(try titles(nil) == ["Neon", "Plain"])
        #expect(try titles("synthwave") == ["Neon"])
        #expect(try titles("") == ["Plain"])
        #expect(try titles("Jazz").isEmpty)
    }

    @Test("artists are found by their exact names")
    func artistsByName() async throws {
        let found = try await ArtistRepository(database).artists(named: ["Vera", "vera", "Nobody"])
        #expect(found.mapValues(\.id) == ["Vera": artist])
    }

    @Test("songs are found by their files, and a file cut into songs as a whole")
    func songsByPath() async throws {
        let plain = try add("Plain")
        let whole = try add("Whole")
        var cut = TrackRecord(filePath: "/Whole.mp3", availability: .present)
        cut.cueStartFrame = 4410
        try TrackRepository(database).insert(cut)
        let found = try await TrackRepository(database).tracks(atPaths: ["/Plain.mp3", "/Whole.mp3", "/gone.mp3"])
        #expect(found.mapValues(\.id) == ["/Plain.mp3": plain, "/Whole.mp3": whole])
        #expect(try await TrackRepository(database).tracks(atPaths: []).isEmpty)
    }

    @discardableResult
    private func add(
        _ title: String,
        disc: Int? = nil,
        track: Int? = nil,
        genre: String? = nil,
        isOnAlbum: Bool = true
    ) throws -> Int64 {
        var record = TrackRecord(filePath: "/\(title).mp3", availability: .present)
        record.title = title
        record.sortTitle = title
        record.artistId = artist
        record.artistName = "Vera"
        record.albumId = isOnAlbum ? album : nil
        record.albumTitle = isOnAlbum ? "Neon" : nil
        record.discNumber = disc
        record.trackNumber = track
        record.genre = genre
        return try #require(try TrackRepository(database).insert(record).id)
    }

    private func play(_ id: Int64, times: Int) throws {
        try database.writer.write { db in
            try db.execute(
                sql: "INSERT INTO profileTrackState (profileId, trackId, playCount) VALUES (1, ?, ?)",
                arguments: [id, times]
            )
        }
    }
}
