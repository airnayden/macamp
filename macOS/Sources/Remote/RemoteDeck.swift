// RemoteDeck — MacAMP as the phone sees it: what plays, what comes next, the library.
//
// It has no logic of its own. Everything is read from, and in `RemoteDeck+Commands` done
// with, the same models the Mac's own screens use, for whoever is listening at the moment.
import AppKit
import DesignSystem
import Persistence
import Services
import ViewModels

@MainActor
final class RemoteDeck {
    /// Owns this one, by way of `RemoteAccessModel`.
    unowned let environment: AppEnvironment
    let settings: AppSettings

    /// What the library knows about the song that plays, and the queue doesn't.
    private struct Facts: Equatable {
        let song: Int64
        let profile: Int64
        var album: String?
        var isFavourite: Bool
    }

    private var facts: Facts?
    private var reading: Task<Void, Never>?
    private(set) var queueVersion = 1
    /// Covers as sharp as a phone shows them.
    private let covers = SongCoverStore(limit: 200)

    nonisolated static let longestList = 200
    private nonisolated static let mostFound = 60
    private nonisolated static let rowCover = 160
    private nonisolated static let bigCover = 900

    init(environment: AppEnvironment, settings: AppSettings) {
        self.environment = environment
        self.settings = settings
        if environment.equalizer.presets.isEmpty { environment.equalizer.loadPresets() }
    }

    var profile: Int64 {
        TrackRowActions(environment: environment).activeProfileId
    }

    var tracks: TrackRepository {
        TrackRepository(environment.database)
    }

    var playlists: PlaylistRepository {
        PlaylistRepository(environment.database)
    }

    func noteQueueChange() {
        queueVersion += 1
    }

    /// - Parameter change: a heart somebody pressed, here or on the Mac.
    func note(_ change: FavouriteChange) {
        guard var known = facts, change.profileId == known.profile, change.trackIds.contains(known.song) else { return }
        known.isFavourite = change.isFavourite
        facts = known
    }
}

// MARK: - How things stand

extension RemoteDeck {
    var state: RemoteState {
        let player = environment.player
        return RemoteState(
            look: look,
            song: player.currentTrack.map(song),
            isPlaying: player.isPlaying,
            elapsed: Self.sound(environment.coordinator.currentTime),
            duration: Self.sound(player.currentTrack.flatMap(\.duration) ?? player.duration),
            volume: Int(Self.sound(Double(player.volume) * 100).rounded()),
            shuffle: player.shuffle,
            repeats: player.repeatMode.rawValue,
            playlist: playingPlaylist,
            equalizer: RemoteState.Equalizer(
                preset: environment.equalizer.selectedPresetName,
                presets: environment.equalizer.presets.map(\.name),
                gains: environment.equalizer.bandGains.map { (Double($0) * 10).rounded() / 10 }
            ),
            queueVersion: queueVersion,
            listsVersion: environment.playlists.revision
        )
    }

    /// Without a device to play on, the player's numbers are none: `NaN` can't be sent, and
    /// can't be made an `Int`.
    nonisolated static func sound(_ value: Double) -> Double {
        value.isFinite ? max(0, value) : 0
    }

    private var playingPlaylist: Int64? {
        guard case let .playlist(id) = environment.currentSource else { return nil }
        return id
    }

    private var look: RemoteState.Look {
        if settings.themePreset == .tube { return .tube }
        let isDark = switch settings.appearance {
        case .dark: true
        case .light: false
        case .system: NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }
        return isDark ? .neon : .day
    }

    private func song(_ track: TrackRef) -> RemoteState.Song {
        let known = facts.flatMap { $0.song == track.trackID && $0.profile == profile ? $0 : nil }
        return RemoteState.Song(
            key: track.id,
            id: track.trackID,
            title: track.shownTitle,
            artist: track.artist,
            album: known?.album,
            format: PlayerBarFormat.text(
                filePath: track.filePath, bitrate: track.bitrate, sampleRate: track.sampleRate
            ),
            isFavourite: known?.isFavourite,
            hasCover: environment.player.artwork != nil
        )
    }

    /// Reads the album and the heart of the song that plays, if they aren't known yet.
    ///
    /// - Parameter found: runs when there is something new to tell.
    func readFacts(found: @escaping @MainActor () -> Void) {
        guard let song = environment.player.currentTrack?.trackID else { return facts = nil }
        let profile = profile
        guard facts?.song != song || facts?.profile != profile else { return }
        facts = nil
        reading?.cancel()
        reading = Task {
            guard let record = await resolve([song]).first, !Task.isCancelled else { return }
            facts = Facts(
                song: song, profile: profile, album: record.track.albumTitle, isFavourite: record.isFavourite
            )
            found()
        }
    }
}

// MARK: - The library

extension RemoteDeck {
    /// Songs by their numbers, in the order given. What isn't in the library any more is left
    /// out.
    func resolve(_ ids: [Int64]) async -> [ProfileScopedTrack] {
        let found = await (try? tracks.resolvedTracks(profileId: profile, trackIds: ids)) ?? [:]
        return ids.compactMap { found[$0] }
    }

    /// `nil` for one that belongs to another listener.
    func playlist(_ id: Int64) -> PlaylistRecord? {
        let found = (try? playlists.fetchPlaylist(id: id)).flatMap(\.self)
        return found?.profileId == profile ? found : nil
    }

    func queue(in language: RemoteLanguage) -> RemoteQueue {
        environment.queue.refresh()
        let name = playingPlaylist.flatMap { playlist($0)?.name }
        return RemoteQueue(
            queued: environment.queue.manualEntries.prefix(Self.longestList).map(RemoteSong.init),
            following: environment.queue.upcoming(limit: Self.longestList).map(RemoteSong.init),
            heading: name.map { language.text(RemoteStrings.from($0)) }
        )
    }

    /// - Parameters:
    ///   - keys: the playlists the phone has on its first page.
    ///   - song: which one to look for in them, if any.
    func allPlaylists(keys: [Int64], song: Int64?, in language: RemoteLanguage) async -> [RemotePlaylist] {
        let page = try? await playlists.playlistsWithTrackCounts(profileId: profile, after: nil, limit: 500)
        let times = await (try? playlists.playingTimes(profileId: profile)) ?? [:]
        var with: Set<Int64>?
        if let song { with = await (try? playlists.playlistIDs(containing: song, profileId: profile)) ?? [] }
        let found = page?.items ?? []
        return found.compactMap { item in
            guard let id = item.playlist.id else { return nil }
            let label = TapeLabel.label(forPlaylist: id)
            return RemotePlaylist(
                id: id,
                name: item.playlist.name,
                length: SongListStrings.summary(
                    count: item.trackCount, seconds: times[id] ?? 0, in: language.locale
                ),
                colours: [label.band, label.stripe, label.shell].map(\.web),
                hasKey: keys.contains(id),
                takesSongs: !item.playlist.isSmartPlaylist,
                hasSong: with.map { $0.contains(id) }
            )
        }
    }

    /// - Parameter start: the first song wanted; long playlists come in pieces.
    func songs(ofPlaylist id: Int64, from start: Int, in language: RemoteLanguage) async -> RemotePlaylistSongs? {
        guard let playlist = playlist(id),
              let entries = try? await playlists.entries(ofPlaylist: id) else { return nil }
        let piece = entries.dropFirst(max(0, start)).prefix(Self.longestList)
        let end = max(0, start) + piece.count
        return await RemotePlaylistSongs(
            id: id,
            name: playlist.name,
            length: SongListStrings.summary(
                count: entries.count, seconds: entries.reduce(0) { $0 + ($1.seconds ?? 0) }, in: language.locale
            ),
            songs: resolve(piece.map(\.trackId)).map { RemoteSong($0.track) },
            next: end < entries.count ? end : nil
        )
    }

    /// What a search finds; the favourites while nothing is looked for.
    func search(_ text: String) async -> [TrackRecord] {
        let tracks = tracks
        let profile = profile
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return await Task.detached {
            if wanted.isEmpty {
                return (try? tracks.favouriteTracks(profileId: profile, limit: Self.mostFound).map(\.track)) ?? []
            }
            return (try? tracks.searchTracks(profileId: profile, query: wanted, limit: Self.mostFound)) ?? []
        }.value
    }
}

// MARK: - Pictures and the wave

extension RemoteDeck {
    /// The small cover beside a song, as a JPEG.
    func cover(ofSong id: Int64) async -> Data? {
        guard let track = await resolve([id]).first?.track else { return nil }
        let image = await environment.songCover(
            for: track,
            maxPixel: Self.rowCover,
            revision: environment.libraryFolders.revision,
            online: settings.onlineCoversEnabled,
            in: covers
        )
        return await Self.jpeg(image)
    }

    /// The cover of the song that plays, large. `nil` when another one plays by now.
    func cover(playing key: UUID) async -> Data? {
        guard environment.player.currentTrack?.id == key else { return nil }
        return await Self.jpeg(AlbumArtImage.decodeOffMain(
            environment.player.artwork?.data, maxPixel: Self.bigCover
        ))
    }

    /// How loud the song that plays is along its way, in `count` steps of `0...100`.
    func wave(playing key: UUID, count: Int) async -> [Int]? {
        guard let track = environment.player.currentTrack, track.id == key, track.isPlayable else { return nil }
        let waveforms = environment.waveforms
        let source = track.decoderSource
        var levels = await waveforms.rememberedWaveform(for: source)
        if levels == nil { levels = await waveforms.measureWaveform(for: source) }
        return levels.map { Self.reduce($0, to: count) }
    }

    nonisolated static func reduce(_ levels: [Float], to count: Int) -> [Int] {
        guard !levels.isEmpty, count > 0 else { return [] }
        return (0 ..< count).map { step in
            let first = step * levels.count / count
            let end = max(first + 1, (step + 1) * levels.count / count)
            let part = levels[first ..< min(end, levels.count)]
            return Int((min(1, max(0, part.reduce(0, +) / Float(part.count))) * 100).rounded())
        }
    }

    private nonisolated static func jpeg(_ image: CGImage?) async -> Data? {
        guard let image else { return nil }
        return await Task.detached(priority: .userInitiated) {
            NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.82])
        }.value
    }
}

private extension ColorValue {
    /// `#ff2e88`
    var web: String {
        "#" + [red, green, blue].map { String(format: "%02x", Int((min(1, max(0, $0)) * 255).rounded())) }.joined()
    }
}
