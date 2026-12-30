import Foundation
import Persistence
import Testing

/// What the screens that show a playlist as a cassette read and write.
@Suite("PlaylistTapesTests")
struct PlaylistTapesTests {
    private let playlists: PlaylistRepository
    private let tracks: TrackRepository
    private let profile: Int64

    init() throws {
        let database = try AppDatabase.makeEmpty()
        playlists = PlaylistRepository(database)
        tracks = TrackRepository(database)
        profile = try #require(ProfileRepository(database).create(ProfileRecord(name: "Listener")).id)
    }

    private func song(_ title: String, _ duration: Double?) throws -> Int64 {
        let record = try tracks.insert(TrackRecord(
            filePath: "/Music/\(UUID().uuidString).flac", title: title, duration: duration
        ))
        return try #require(record.id)
    }

    @Test("a playlist lasts as long as its songs, and other profiles' lists stay out")
    func times() async throws {
        let mine = try #require(try await playlists.create(named: "Mine", profileId: profile).id)
        let empty = try #require(try await playlists.create(named: "Empty", profileId: profile).id)
        let theirs = try #require(
            try await playlists.create(named: "Theirs", profileId: ProfileRecord.guestID).id
        )
        for id in try [song("One", 100), song("Two", nil), song("Three", 60.5)] {
            try await playlists.addTrack(trackId: id, toPlaylist: mine)
            try await playlists.addTrack(trackId: id, toPlaylist: theirs)
        }

        let times = try await playlists.playingTimes(profileId: profile)
        #expect(times == [mine: 160.5])
        #expect(times[empty] == nil)
    }

    @Test("all songs come back in the playlist's own order")
    func order() async throws {
        let list = try #require(try await playlists.create(named: "Mine", profileId: profile).id)
        let ids = try ["C", "A", "B"].map { try song($0, 10) }
        for id in ids {
            try await playlists.addTrack(trackId: id, toPlaylist: list)
        }
        try await playlists.reorder(playlistId: list, orderedTrackIds: [ids[2], ids[0], ids[1]])
        let titles = try await playlists.songs(inPlaylist: list).map(\.title)
        #expect(titles == ["B", "C", "A"])
        #expect(try await playlists.songs(inPlaylist: 9999).isEmpty)
    }

    @Test("the playlists a song is in are found, and only this listener's")
    func containing() async throws {
        let one = try #require(try await playlists.create(named: "One", profileId: profile).id)
        let two = try #require(try await playlists.create(named: "Two", profileId: profile).id)
        let theirs = try #require(
            try await playlists.create(named: "Theirs", profileId: ProfileRecord.guestID).id
        )
        let song = try song("Song", 10), other = try self.song("Other", 10)
        for list in [one, theirs] {
            try await playlists.addTrack(trackId: song, toPlaylist: list)
        }
        try await playlists.addTrack(trackId: other, toPlaylist: two)
        #expect(try await playlists.playlistIDs(containing: song, profileId: profile) == [one])
        #expect(try await playlists.playlistIDs(containing: 9999, profileId: profile).isEmpty)
    }

    // MARK: - Places

    /// A playlist with `songs` in it, each named after its place and `10 * place` long.
    private func list(_ songs: [Int64]) async throws -> Int64 {
        let id = try #require(try await playlists.create(named: "Mine", profileId: profile).id)
        for song in songs {
            try await playlists.addTrack(trackId: song, toPlaylist: id)
        }
        return id
    }

    @Test("a song that is in a playlist twice has two places")
    func places() async throws {
        let one = try song("One", 10)
        let two = try song("Two", nil)
        let list = try await list([one, two, one])
        let entries = try await playlists.entries(ofPlaylist: list)
        #expect(entries.map(\.trackId) == [one, two, one])
        #expect(entries.map(\.seconds) == [10, nil, 10])
        #expect(Set(entries.map(\.id)).count == 3)
        #expect(try await playlists.entries(ofPlaylist: 9999).isEmpty)
    }

    @Test("places are found by title, artist, album and genre")
    func filteredPlaces() async throws {
        func insert(_ title: String, artist: String?, album: String?, genre: String?) throws -> Int64 {
            var record = TrackRecord(filePath: "/Music/\(title).mp3", title: title, artistName: artist)
            record.albumTitle = album
            record.genre = genre
            return try #require(try tracks.insert(record).id)
        }
        let tram = try insert(
            "\u{41D}\u{43E}\u{449}\u{435}\u{43D} \u{442}\u{440}\u{430}\u{43C}\u{432}\u{430}\u{439}",
            artist: "5",
            album: nil,
            genre: "Rock"
        )
        let motel = try insert("Motel", artist: "Night Pool", album: "Hours", genre: "rock")
        let plain = try insert("Plain", artist: nil, album: "Night", genre: nil)
        let list = try await list([tram, motel, plain])

        func find(_ text: String?, genre: String? = nil) async throws -> [Int64] {
            try await playlists.entries(ofPlaylist: list, genre: genre, containing: text).map(\.trackId)
        }
        #expect(try await find("night") == [motel, plain])
        #expect(try await find("\u{422}\u{420}\u{410}\u{41C}") == [tram])
        #expect(try await find("%").isEmpty)
        #expect(try await find("  ") == [tram, motel, plain])
        #expect(try await find(nil, genre: "rock") == [tram, motel])
        #expect(try await find(nil, genre: "") == [plain])
        #expect(try await find("night", genre: "Rock") == [motel])
    }

    @Test("taking one place away leaves the same song at its other place")
    func removingPlaces() async throws {
        let one = try song("One", 10)
        let two = try song("Two", 10)
        let list = try await list([one, two, one])
        let other = try await self.list([one])
        let entries = try await playlists.entries(ofPlaylist: list)
        try await playlists.removeEntries([entries[2].id], fromPlaylist: list)
        #expect(try await playlists.entries(ofPlaylist: list) == Array(entries.prefix(2)))
        // A place of another playlist is not touched, whatever id is asked for.
        let foreign = try #require(try await playlists.entries(ofPlaylist: other).first)
        try await playlists.removeEntries([foreign.id], fromPlaylist: list)
        #expect(try await playlists.entries(ofPlaylist: other).count == 1)
    }

    @Test("a new order keeps the places' ids")
    func arranging() async throws {
        let songs = try (1 ... 4).map { try song("\($0)", 10) }
        let list = try await list(songs)
        let entries = try await playlists.entries(ofPlaylist: list)
        let order = [entries[3], entries[0], entries[2], entries[1]]
        try await playlists.arrangeEntries(order.map(\.id), inPlaylist: list)
        #expect(try await playlists.entries(ofPlaylist: list) == order)
        // The end is still the end for a song added now.
        try await playlists.addTrack(trackId: songs[0], toPlaylist: list)
        #expect(try await playlists.entries(ofPlaylist: list).last?.trackId == songs[0])
    }

    @Test("an order made from an outdated list is refused and changes nothing")
    func outdatedOrder() async throws {
        let songs = try (1 ... 3).map { try song("\($0)", 10) }
        let list = try await list(songs)
        let entries = try await playlists.entries(ofPlaylist: list)
        await #expect(throws: PlaylistMembershipError.changed(id: list)) {
            try await playlists.arrangeEntries([entries[1].id, entries[0].id], inPlaylist: list)
        }
        await #expect(throws: PlaylistMembershipError.changed(id: list)) {
            try await playlists.arrangeEntries(entries.map(\.id) + [entries[0].id], inPlaylist: list)
        }
        #expect(try await playlists.entries(ofPlaylist: list) == entries)
    }

    @Test("the cassette a playlist is on is kept with it")
    func cassette() async throws {
        let list = try await list([])
        #expect(try playlists.fetchPlaylist(id: list)?.tapeMinutes == nil)
        try await playlists.setTape(minutes: 60, ofPlaylist: list)
        #expect(try playlists.fetchPlaylist(id: list)?.tapeMinutes == 60)
        try await playlists.setTape(minutes: nil, ofPlaylist: list)
        #expect(try playlists.fetchPlaylist(id: list)?.tapeMinutes == nil)
    }

    @Test("songs are read by id")
    func byId() async throws {
        let one = try song("One", 10)
        #expect(try await tracks.tracks(ids: [one, 9999]).map(\.id) == [one])
        #expect(try await tracks.tracks(ids: []).isEmpty)
    }
}
