// PlaylistActions — playing a playlist, wherever it is shown. What plays is what fits on the
// playlist's cassette, so that a drive of an hour gets an hour of music.
import Persistence
import Services
import SwiftUI
import ViewModels

@MainActor
struct PlaylistActions {
    let environment: AppEnvironment

    func isPlaying(_ playlistId: Int64?) -> Bool {
        guard let playlistId else { return false }
        return environment.currentSource == .playlist(id: playlistId)
    }

    /// - Parameter place: where in the playlist to start, `nil` for the beginning.
    func play(_ playlist: PlaylistRecord, from place: Int? = nil, shuffled: Bool = false) {
        guard let id = playlist.id else { return }
        Task {
            let songs = await (try? PlaylistRepository(environment.database).songs(inPlaylist: id)) ?? []
            play(songs, of: playlist, from: place, shuffled: shuffled)
        }
    }

    /// Stops and starts the playlist that is playing; puts any other one in.
    func toggle(_ playlist: PlaylistRecord, from place: Int? = nil) {
        if isPlaying(playlist.id) {
            environment.player.togglePlayPause()
        } else {
            play(playlist, from: place)
        }
    }

    /// - Parameter songs: the whole playlist, in its order.
    func play(_ songs: [TrackRecord], of playlist: PlaylistRecord, from place: Int?, shuffled: Bool) {
        let tape = Tape(
            lengths: songs.map(\.duration),
            side: PlaylistTapeModel.sideLength(minutes: playlist.tapeMinutes)
        )
        let cut = Self.cut(tape, from: place ?? 0)
        start(Array(songs[cut.songs]), of: playlist, at: cut.start, shuffled: place == nil ? shuffled : nil)
    }

    /// Only the given songs, whatever cassette the playlist is on.
    ///
    /// - Parameter shuffled: `nil` leaves the player set the way it is, as for a song that
    ///   was clicked.
    func start(_ songs: [TrackRecord], of playlist: PlaylistRecord, at index: Int, shuffled: Bool?) {
        guard let id = playlist.id, songs.indices.contains(index) else { return }
        let refs = songs.map { TrackRef(record: $0) }
        environment.coordinator.setQueue(
            shuffled == true ? refs.shuffled() : refs,
            startingAt: index,
            source: .playlist(id: id)
        )
        if let shuffled { environment.player.setShuffle(shuffled) }
        environment.queue.refresh()
    }

    /// The songs that go into the player together, and which of them is first. A song that
    /// did not fit on the cassette starts the ones that did not.
    static func cut(_ tape: Tape, from place: Int) -> (songs: Range<Int>, start: Int) {
        place < tape.endIndex
            ? (0 ..< tape.endIndex, max(0, place))
            : (tape.endIndex ..< tape.songCount, place - tape.endIndex)
    }

    // MARK: While it plays

    /// Lets a playlist that is playing go on with its new order or cassette, without
    /// interrupting the song.
    ///
    /// Only when all of the tape is in the player. After "play these three songs" the rest
    /// of the playlist has no business there.
    ///
    /// - Parameters:
    ///   - before: the track ids that were on the tape until now.
    ///   - after: the songs that are on it from now on, in their order.
    func refit(from before: [Int64], to after: [TrackRecord], of playlistId: Int64) {
        guard isPlaying(playlistId) else { return }
        let coordinator = environment.coordinator
        let current = coordinator.current?.trackID
        func others(_ ids: some Sequence<Int64>) -> Set<Int64> {
            Set(ids).subtracting([current].compactMap(\.self))
        }
        guard others(coordinator.queue.compactMap(\.trackID)) == others(before) else { return }

        let wanted = Set(after.compactMap(\.id))
        for (index, song) in coordinator.queue.enumerated().reversed()
            where song.id != coordinator.current?.id && !wanted.contains(song.trackID ?? 0)
        {
            coordinator.remove(at: index)
        }
        let present = Set(coordinator.queue.compactMap(\.trackID))
        coordinator.append(contentsOf: after.filter { !present.contains($0.id ?? 0) }.map { TrackRef(record: $0) })
        // Does nothing while a song that was just taken off the playlist plays to its end.
        coordinator.reorderQueue(after.map { TrackRef(record: $0) })
        environment.queue.refresh()
    }
}
