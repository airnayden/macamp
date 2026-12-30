import Foundation
import Persistence
import Testing
@testable import ViewModels

@MainActor
@Suite("PlaylistTapeModel")
struct PlaylistTapeModelTests {
    private let playlists: PlaylistRepository
    private let tracks: TrackRepository

    init() throws {
        let database = try AppDatabase.makeEmpty()
        playlists = PlaylistRepository(database)
        tracks = TrackRepository(database)
    }

    /// A playlist of songs named "0", "1" and so on, of the given lengths in minutes.
    private func makePlaylist(_ minutes: [Double], tape: Int? = nil) async throws -> PlaylistRecord {
        var playlist = try await playlists.create(named: "Mix", profileId: ProfileRecord.guestID)
        let id = try #require(playlist.id)
        for (index, length) in minutes.enumerated() {
            let record = TrackRecord(
                filePath: "/Music/\(UUID().uuidString).flac",
                title: "\(index)",
                duration: length * 60
            )
            let song = try tracks.insert(record)
            try await playlists.addTrack(trackId: #require(song.id), toPlaylist: id)
        }
        if let tape {
            try await playlists.setTape(minutes: tape, ofPlaylist: id)
            playlist.tapeMinutes = tape
        }
        return playlist
    }

    private func makeModel(
        _ playlist: PlaylistRecord,
        onWrite: @escaping @MainActor () -> Void = {}
    ) async -> PlaylistTapeModel {
        let model = PlaylistTapeModel(playlist: playlist, playlists: playlists, tracks: tracks, onWrite: onWrite)
        await model.load()
        return model
    }

    /// Headings as letters, songs as their titles.
    private func picture(_ model: PlaylistTapeModel) -> String {
        model.lines.map { line in
            switch line {
            case .side(.front): "A"
            case .side(.back): "B"
            case .leftOver: "-"
            case let .song(entry): model.songs[entry.trackId]?.title ?? "?"
            }
        }.joined(separator: " ")
    }

    @Test("a playlist without a cassette is on one side, with no heading over it")
    func wholeList() async throws {
        let model = try await makeModel(makePlaylist([10, 10, 10, 10]))
        #expect(model.isLoaded)
        #expect(picture(model) == "0 1 2 3")
        #expect(model.playingTime == 2400)
    }

    @Test("an empty playlist has no sides, on a cassette either")
    func empty() async throws {
        #expect(try await makeModel(makePlaylist([])).lines.isEmpty)
        #expect(try await makeModel(makePlaylist([], tape: 60)).lines.isEmpty)
    }

    @Test("a cassette shows both sides and what does not fit on them")
    func cassette() async throws {
        let model = try await makeModel(makePlaylist([20, 9, 20, 20, 5], tape: 60))
        #expect(picture(model) == "A 0 1 B 2 - 3 4")
        let short = try await makeModel(makePlaylist([10], tape: 60))
        #expect(picture(short) == "A 0 B")
    }

    @Test("another cassette is kept with the playlist")
    func changingTheCassette() async throws {
        var writes = 0
        let playlist = try await makePlaylist([20, 20, 20])
        let model = await makeModel(playlist) { writes += 1 }
        model.setMinutes(46)
        #expect(picture(model) == "A 0 B 1 - 2")
        await model.finishWriting()
        #expect(try playlists.fetchPlaylist(id: model.playlistId)?.tapeMinutes == 46)
        model.setMinutes(nil)
        #expect(picture(model) == "0 1 2")
        await model.finishWriting()
        #expect(try playlists.fetchPlaylist(id: model.playlistId)?.tapeMinutes == nil)
        #expect(writes == 2)
    }

    @Test("a song moves from one side to the other, headings and all")
    func moving() async throws {
        let model = try await makeModel(makePlaylist([10, 10, 10, 10], tape: 46))
        // Lines: A 0 1 B 2 3. The last song goes to the very top, above the heading.
        model.moveLines(from: IndexSet(integer: 5), to: 0)
        #expect(picture(model) == "A 3 0 B 1 2")
        // And song 1 to the end.
        model.moveLines(from: IndexSet(integer: 4), to: 6)
        #expect(picture(model) == "A 3 0 B 2 1")
        await model.finishWriting()
        let other = await makeModel(PlaylistRecord(id: model.playlistId, name: "Mix", tapeMinutes: 46))
        #expect(picture(other) == "A 3 0 B 2 1")
        #expect(other.entries == model.entries)
    }

    @Test("a move that changes nothing is not written")
    func movingNowhere() async throws {
        var writes = 0
        let model = try await makeModel(makePlaylist([20, 10], tape: 46)) { writes += 1 }
        // Song 0 to just below its own heading, song 1 to the end where it is.
        model.moveLines(from: IndexSet(integer: 1), to: 1)
        model.moveLines(from: IndexSet(integer: 3), to: 4)
        await model.finishWriting()
        #expect(writes == 0)
    }

    @Test("removing takes the picked place, not the song's other one")
    func removing() async throws {
        let playlist = try await makePlaylist([10, 10, 10])
        let playlistId = try #require(playlist.id)
        let first = try #require(try await playlists.entries(ofPlaylist: playlistId).first)
        try await playlists.addTrack(trackId: first.trackId, toPlaylist: playlistId)
        let model = await makeModel(playlist)
        #expect(model.entries.count == 4)
        try model.remove([#require(model.entries.last).id])
        #expect(picture(model) == "0 1 2")
        await model.finishWriting()
        #expect(try await playlists.entries(ofPlaylist: model.playlistId) == model.entries)
        #expect(try tracks.fetchTrack(id: first.trackId) != nil)
    }

    @Test("a filter shows matching songs without sides and lets nothing be moved")
    func filtering() async throws {
        let model = try await makeModel(makePlaylist([10, 10, 10], tape: 60))
        await model.setFilter(.init(text: "1"))
        #expect(picture(model) == "1")
        model.moveLines(from: IndexSet(integer: 0), to: 1)
        #expect(model.entries.count == 3)
        model.remove(Set(model.shownEntries.map(\.id)))
        #expect(model.lines.isEmpty)
        await model.setFilter(.init(text: " "))
        #expect(model.shownEntries.count == 2)
        #expect(model.lines.first == .side(.front))
    }

    @Test("an outdated order is refused and the real one comes back")
    func outdated() async throws {
        let model = try await makeModel(makePlaylist([10, 10, 10]))
        let gone = try #require(model.entries.first)
        try await playlists.removeEntries([gone.id], fromPlaylist: model.playlistId)
        model.moveLines(from: IndexSet(integer: model.lines.count - 1), to: 0)
        await model.finishWriting()
        // The reading that follows a refused change is a task of its own.
        for _ in 0 ..< 200 where model.entries.count != 2 {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(model.entries.count == 2)
        #expect(!model.entries.contains(gone))
    }

    @Test("a long playlist has all its places at once and reads its songs as they are needed")
    func long() async throws {
        let model = try await makeModel(makePlaylist(Array(repeating: 3, count: 320)))
        #expect(model.entries.count == 320)
        #expect(model.songs.count == PlaylistTapeModel.pageSize)
        let last = try #require(model.entries.last)
        #expect(model.songs[last.trackId] == nil)
        await model.loadSongs(around: last)
        #expect(model.songs[last.trackId]?.title == "319")
        #expect(model.songs.count < 320)
        let all = await model.songs(at: Set(model.entries.map(\.id)))
        #expect(all.map(\.title) == (0 ..< 320).map { "\($0)" })
    }
}
