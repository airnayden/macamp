// PlaylistTapeModel — one playlist as the listener sees it: a cassette with two sides.
//
// It knows every place in the playlist from the start, which takes a few bytes a song, and
// reads the songs themselves only as they come into view. So the sides add up and any song
// can be moved anywhere, in a playlist of fifty thousand as well.
import Foundation
import Observation
import Persistence

@MainActor
@Observable
public final class PlaylistTapeModel {
    /// What the list shows, from top to bottom.
    public enum Line: Identifiable, Sendable, Equatable {
        case side(Tape.Side)
        /// Above the songs that fit on neither side.
        case leftOver
        case song(PlaylistEntry)

        public var id: String {
            switch self {
            case let .side(side): "side.\(side.rawValue)"
            case .leftOver: "leftOver"
            case let .song(entry): "song.\(entry.id)"
            }
        }

        public var entry: PlaylistEntry? {
            if case let .song(entry) = self { entry } else { nil }
        }
    }

    /// Narrows the list. While it does, the songs are not on sides and stay in their order.
    public struct Filter: Sendable, Equatable {
        /// `nil` for every song, `""` for the ones without a genre.
        public var genre: String?
        public var text: String

        public init(genre: String? = nil, text: String = "") {
            self.genre = genre
            self.text = text
        }

        public var isOn: Bool {
            genre != nil || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// The cassettes there are, in minutes for both sides together.
    public static let cassettes = [46, 60, 90]

    public let playlistId: Int64
    public private(set) var entries: [PlaylistEntry] = []
    public private(set) var tape = Tape(lengths: [])
    /// The cassette the playlist is on, `nil` for one as long as the playlist.
    public private(set) var minutes: Int?
    public private(set) var lines: [Line] = []
    public private(set) var filter = Filter()
    /// `false` until the first read is done.
    public private(set) var isLoaded = false
    /// The songs read so far, by track id.
    public private(set) var songs: [Int64: TrackRecord] = [:]

    @ObservationIgnored private let playlists: PlaylistRepository
    @ObservationIgnored private let tracks: TrackRepository
    @ObservationIgnored private let onWrite: @MainActor () -> Void
    @ObservationIgnored private var matches: [PlaylistEntry]?
    @ObservationIgnored private var requested: Set<Int64> = []
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    /// Goes up with every change made here, so a slower read does not bring the old order back.
    @ObservationIgnored private var changes = 0

    static let pageSize = 100

    /// - Parameter onWrite: runs after a change is in the database.
    public init(
        playlist: PlaylistRecord,
        playlists: PlaylistRepository,
        tracks: TrackRepository,
        onWrite: @escaping @MainActor () -> Void = {}
    ) {
        playlistId = playlist.id ?? 0
        minutes = playlist.tapeMinutes
        self.playlists = playlists
        self.tracks = tracks
        self.onWrite = onWrite
    }

    /// Seconds one side takes, `nil` for a tape as long as the playlist.
    public var sideLength: Double? {
        Self.sideLength(minutes: minutes)
    }

    public nonisolated static func sideLength(minutes: Int?) -> Double? {
        minutes.map { Double($0) * 30 }
    }

    /// Seconds of the whole playlist.
    public var playingTime: Double {
        entries.reduce(0) { $0 + ($1.seconds ?? 0) }
    }

    /// The songs on screen, in their order.
    public var shownEntries: [PlaylistEntry] {
        matches ?? entries
    }
}

// MARK: - Reading

public extension PlaylistTapeModel {
    /// Reads the playlist, or reads it again after something changed it.
    func load() async {
        await lastWrite?.value
        let mark = changes
        guard let found = try? await playlists.entries(ofPlaylist: playlistId) else {
            isLoaded = true
            return
        }
        // What is on screen already may have been changed too: a tag, a missing file.
        let wanted = found.prefix(Self.pageSize).map(\.trackId) + found.map(\.trackId).filter { songs[$0] != nil }
        let read = await read(wanted)
        guard !Task.isCancelled else { return }
        guard mark == changes else { return await load() }
        songs = read
        requested = Set(read.keys)
        show(found)
        isLoaded = true
        if filter.isOn { await applyFilter() }
    }

    func setFilter(_ filter: Filter) async {
        guard filter != self.filter else { return }
        self.filter = filter
        await applyFilter()
    }

    /// Reads the songs around one that came into view.
    func loadSongs(around entry: PlaylistEntry) async {
        guard !requested.contains(entry.trackId) else { return }
        let list = shownEntries
        guard let index = list.firstIndex(where: { $0.id == entry.id }) else { return }
        let page = list[max(0, index - Self.pageSize / 2) ..< min(list.count, index + Self.pageSize)]
        let missing = page.map(\.trackId).filter { !requested.contains($0) }
        requested.formUnion(missing)
        let read = await read(missing)
        songs.merge(read) { _, new in new }
        // One that could not be read may be asked for again.
        requested.subtract(missing.filter { read[$0] == nil })
    }

    /// The songs at the given places, in the order of the list, read now where needed.
    func songs(at ids: Set<Int64>) async -> [TrackRecord] {
        let picked = shownEntries.filter { ids.contains($0.id) }
        let read = await read(picked.map(\.trackId).filter { songs[$0] == nil })
        return picked.compactMap { songs[$0.trackId] ?? read[$0.trackId] }
    }

    /// The ones of these that were read already.
    func loadedSongs(at ids: Set<Int64>) -> [TrackRecord] {
        shownEntries.filter { ids.contains($0.id) }.compactMap { songs[$0.trackId] }
    }
}

// MARK: - Changing

public extension PlaylistTapeModel {
    /// Moves lines the way a list reports it. The headings take no part: a song let go
    /// above "Side B" is simply the last one before it.
    func moveLines(from source: IndexSet, to destination: Int) {
        guard matches == nil else { return }
        var moved = lines
        moved.move(fromOffsets: source, toOffset: destination)
        let order = moved.compactMap(\.entry)
        guard order != entries else { return }
        changes += 1
        show(order)
        write { try await $0.arrangeEntries(order.map(\.id), inPlaylist: $1) }
    }

    /// Takes songs off the playlist. They stay in the library.
    func remove(_ ids: Set<Int64>) {
        let gone = entries.filter { ids.contains($0.id) }.map(\.id)
        guard !gone.isEmpty else { return }
        changes += 1
        matches?.removeAll { ids.contains($0.id) }
        show(entries.filter { !ids.contains($0.id) })
        write { try await $0.removeEntries(gone, fromPlaylist: $1) }
    }

    /// Puts the playlist on another cassette.
    func setMinutes(_ minutes: Int?) {
        guard minutes != self.minutes else { return }
        self.minutes = minutes
        show(entries)
        write { try await $0.setTape(minutes: minutes, ofPlaylist: $1) }
    }

    /// Waits until everything changed so far is in the database.
    func finishWriting() async {
        await lastWrite?.value
    }
}

private extension PlaylistTapeModel {
    func show(_ entries: [PlaylistEntry]) {
        self.entries = entries
        tape = Tape(lengths: entries.map(\.seconds), side: sideLength)
        if let matches {
            lines = matches.map(Line.song)
            return
        }
        guard !entries.isEmpty else {
            lines = []
            return
        }
        var lines = [Line.side(.front)] + entries[..<tape.turnIndex].map(Line.song)
        // A cassette has a back even with nothing on it, and how much still fits is worth
        // knowing.
        if tape.hasBack || minutes != nil {
            lines.append(.side(.back))
            lines += entries[tape.turnIndex ..< tape.endIndex].map(Line.song)
        }
        if tape.endIndex < entries.count {
            lines.append(.leftOver)
            lines += entries[tape.endIndex...].map(Line.song)
        }
        self.lines = lines
    }

    func applyFilter() async {
        let wanted = filter
        guard wanted.isOn else {
            matches = nil
            show(entries)
            return
        }
        let found = try? await playlists.entries(
            ofPlaylist: playlistId,
            genre: wanted.genre,
            containing: wanted.text
        )
        guard wanted == filter, let found else { return }
        matches = found
        show(entries)
    }

    func read(_ ids: [Int64]) async -> [Int64: TrackRecord] {
        var found: [Int64: TrackRecord] = [:]
        var rest = Array(Set(ids))[...]
        while !rest.isEmpty {
            // `tracks(ids:)` answers for as many songs at a time.
            let chunk = Array(rest.prefix(TrackRepository.tracksPerRead))
            rest = rest.dropFirst(chunk.count)
            for track in await (try? tracks.tracks(ids: chunk)) ?? [] {
                if let id = track.id { found[id] = track }
            }
        }
        return found
    }

    /// One change after the other, in the order they were made. One that fails brings the
    /// playlist back the way it really is.
    func write(_ change: @escaping @Sendable (PlaylistRepository, Int64) async throws -> Void) {
        let before = lastWrite
        let repository = playlists
        let playlistId = playlistId
        lastWrite = Task { [weak self] in
            await before?.value
            let isWritten = await (try? change(repository, playlistId)) != nil
            guard let self else { return }
            if isWritten { onWrite() } else { Task { await self.load() } }
        }
    }
}
