import Foundation
import Persistence
import Testing

/// What the tape shelf reads: how long a playlist plays, and all of its songs at once.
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
}
