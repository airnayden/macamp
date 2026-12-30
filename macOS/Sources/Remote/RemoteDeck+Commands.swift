// RemoteDeck+Commands — what the keys on the phone do. Every one of them has a key on the
// Mac that does the same.
import Persistence
import Services
import ViewModels

extension RemoteDeck {
    /// - Returns: whether it could be done. `RemoteCommand.key` is the phone's own business
    ///   and never gets here.
    func perform(_ command: RemoteCommand) async -> Bool {
        if transport(command) { return true }
        if let isDone = sound(command) { return isDone }
        if let isDone = await play(command) { return isDone }
        return await keep(command)
    }

    private func transport(_ command: RemoteCommand) -> Bool {
        let player = environment.player
        switch command {
        case .play: player.play()
        case .pause: player.pause()
        case .toggle: player.togglePlayPause()
        case .next: player.next()
        case .previous: player.previous()
        case .mute: player.toggleMute()
        default: return false
        }
        return true
    }

    /// `nil` for a command that isn't about how it plays.
    private func sound(_ command: RemoteCommand) -> Bool? {
        let player = environment.player
        switch command {
        case let .seek(seconds): return seek(to: seconds)
        case let .preset(name): return applyPreset(name)
        case let .band(index, gain): return setBand(index, to: gain)
        case let .volume(level): player.setVolume(Float(min(100, max(0, level))) / 100)
        case let .shuffle(isOn): player.setShuffle(isOn)
        case let .repeats(mode): player.setRepeatMode(mode)
        default: return nil
        }
        return true
    }

    /// `nil` for a command that isn't about what plays.
    private func play(_ command: RemoteCommand) async -> Bool? {
        switch command {
        case let .jump(key): jump(to: key)
        case let .playPlaylist(id, place, shuffled): await playPlaylist(id, from: place, shuffled: shuffled)
        case let .playFound(song, search): await play(song, foundBy: search)
        case let .playNext(song): await queue(song, isNext: true)
        case let .enqueue(song): await queue(song, isNext: false)
        default: nil
        }
    }

    private func keep(_ command: RemoteCommand) async -> Bool {
        switch command {
        case let .add(song, playlist): await add(song, to: playlist)
        case let .favourite(song, isFavourite): await setFavourite(song, to: isFavourite)
        default: false
        }
    }

    private func playPlaylist(_ id: Int64, from place: Int?, shuffled: Bool) async -> Bool {
        guard let playlist = playlist(id), let songs = try? await playlists.songs(inPlaylist: id),
              songs.indices.contains(place ?? 0)
        else { return false }
        PlaylistActions(environment: environment).play(songs, of: playlist, from: place, shuffled: shuffled)
        return true
    }

    private func play(_ song: Int64, foundBy search: String) async -> Bool {
        let found = await self.search(search)
        guard found.contains(where: { $0.id == song }) else { return false }
        TrackRowActions(environment: environment).play(
            found.map { TrackRef(record: $0) },
            startingAt: song,
            source: search.isEmpty ? .favourites : .search
        )
        return true
    }

    private func queue(_ song: Int64, isNext: Bool) async -> Bool {
        guard let track = await resolve([song]).first?.track else { return false }
        let actions = TrackRowActions(environment: environment)
        let songs = [TrackRef(record: track)]
        if isNext { actions.playNext(songs) } else { actions.enqueue(songs) }
        return true
    }

    private func seek(to seconds: Double) -> Bool {
        let player = environment.player
        guard let track = player.currentTrack, seconds.isFinite else { return false }
        // Right after a song started the player doesn't know yet how long it is.
        let end = max(Self.sound(environment.coordinator.duration), Self.sound(track.duration ?? 0))
        player.seek(to: min(max(0, seconds), end))
        return true
    }

    private func applyPreset(_ name: String) -> Bool {
        let equalizer = environment.equalizer
        guard equalizer.presets.contains(where: { $0.name == name }) else { return false }
        equalizer.applyPreset(named: name)
        return true
    }

    private func setBand(_ index: Int, to gain: Double) -> Bool {
        let equalizer = environment.equalizer
        guard equalizer.bandGains.indices.contains(index), gain.isFinite else { return false }
        equalizer.setBandGain(index, dB: Float(min(12, max(-12, gain))))
        return true
    }

    private func jump(to key: UUID) -> Bool {
        let queue = environment.queue
        queue.refresh()
        if let place = queue.manualEntries.firstIndex(where: { $0.id == key }) {
            queue.playManual(at: place)
            return true
        }
        guard let song = queue.entries.first(where: { $0.id == key }) else { return false }
        queue.play(song)
        return true
    }

    /// A song goes into a playlist once. What fills itself by a rule takes none.
    private func add(_ song: Int64, to id: Int64) async -> Bool {
        guard let playlist = playlist(id), !playlist.isSmartPlaylist, await !resolve([song]).isEmpty,
              await (try? playlists.containsTrack(playlistId: id, trackId: song)) == false
        else { return false }
        return await (try? environment.playlists.addTrack(song, toPlaylist: id)) != nil
    }

    private func setFavourite(_ song: Int64, to isFavourite: Bool) async -> Bool {
        let profile = profile
        guard await !resolve([song]).isEmpty else { return false }
        let isDone: Void? = try? await tracks.setFavourite(profileId: profile, trackId: song, isFavourite: isFavourite)
        guard isDone != nil else { return false }
        environment.announceFavourites(
            FavouriteChange(profileId: profile, trackIds: [song], isFavourite: isFavourite)
        )
        return true
    }
}
