// AppEnvironment+Playing — starting songs, the same way from every screen.
import Persistence
import Services

extension AppEnvironment {
    var activeProfileId: Int64 {
        profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    /// Plays a list from one of its songs. Shuffle stays the way the listener left it.
    func play(_ songs: [TrackRecord], from song: TrackRecord, source: PlaybackSource) {
        guard let start = songs.firstIndex(where: { $0.id == song.id }) else { return }
        coordinator.setQueue(songs.map { TrackRef(record: $0) }, startingAt: start, source: source)
        queue.refresh()
    }

    /// Plays a whole list, in its order or mixed.
    func playAll(_ songs: [TrackRecord], shuffled: Bool, source: PlaybackSource) {
        guard !songs.isEmpty else { return }
        player.setShuffle(shuffled)
        coordinator.setQueue(
            songs.map { TrackRef(record: $0) },
            startingAt: shuffled ? Int.random(in: songs.indices) : 0,
            source: source
        )
        queue.refresh()
    }

    /// The song that plays, looked at again: pauses it or goes on. Any other song starts.
    func playOrPause(_ songs: [TrackRecord], at song: TrackRecord, source: PlaybackSource) {
        if song.id != nil, song.id == player.currentTrack?.trackID {
            player.togglePlayPause()
        } else {
            play(songs, from: song, source: source)
        }
    }
}

extension AppEnvironment {
    /// What the library knows about a song of the queue.
    func record(of track: TrackRef) async -> TrackRecord? {
        guard let id = track.trackID else { return nil }
        let found = try? await database.writer.read { try TrackRecord.fetchOne($0, key: id) }
        return found ?? nil
    }
}

extension TrackRef {
    /// Its name, or that of its file.
    var shownTitle: String {
        title ?? url.deletingPathExtension().lastPathComponent
    }
}
