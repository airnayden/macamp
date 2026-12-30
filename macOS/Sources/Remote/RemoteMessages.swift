// RemoteMessages — what the Mac and the phone say to each other, as JSON.
//
// Songs and playlists go by their number. Where a file is on the disk is never said.
import Foundation
import Persistence
import Services

/// How things stand; sent whenever something of it changes.
struct RemoteState: Encodable, Equatable {
    struct Song: Encodable, Equatable {
        /// This very entry of the queue. The same song may be in it twice.
        let key: UUID
        /// `nil` for a file that isn't in the library.
        let id: Int64?
        let title: String
        let artist: String?
        var album: String?
        /// `FLAC, 96 kHz`
        let format: String
        /// `nil` while it isn't known, and for a file that isn't in the library.
        var isFavourite: Bool?
        let hasCover: Bool
    }

    struct Equalizer: Encodable, Equatable {
        /// `nil` after somebody moved a fader.
        let preset: String?
        let presets: [String]
        /// Ten, in dB, from the lowest to the highest.
        let gains: [Double]
    }

    enum Look: String, Encodable {
        case neon, day, tube
    }

    let look: Look
    let song: Song?
    let isPlaying: Bool
    /// Seconds of the song that are past. The phone counts on from there by itself.
    var elapsed: Double
    let duration: Double
    /// `0...100`
    let volume: Int
    let shuffle: Bool
    let repeats: String
    /// The playlist that plays, if it is one.
    let playlist: Int64?
    let equalizer: Equalizer
    /// Goes up when what comes next may have changed, so the phone knows to ask.
    let queueVersion: Int
    /// The same for the playlists.
    let listsVersion: Int
    /// MacAMP's own. A page that stayed open through an update sees it change, and loads anew.
    var version = RemotePage.version

    /// Whether `other` says something this one didn't. A song that simply played on is no
    /// news.
    func isNews(comparedTo other: RemoteState, after seconds: Double) -> Bool {
        var expected = other
        expected.elapsed = elapsed
        guard expected == self else { return true }
        return abs(elapsed - (other.elapsed + (isPlaying ? seconds : 0))) > 1.2
    }
}

/// A song in a list.
struct RemoteSong: Encodable, Equatable {
    /// Which entry of the queue; `nil` in other lists.
    var key: UUID?
    let id: Int64?
    let title: String
    let artist: String?
    let seconds: Double?

    init(_ track: TrackRecord) {
        id = track.id
        title = track.displayTitle
        artist = track.artistName
        seconds = track.duration
    }

    init(_ track: TrackRef) {
        key = track.id
        id = track.trackID
        title = track.shownTitle
        artist = track.artist
        seconds = track.duration
    }
}

struct RemoteQueue: Encodable, Equatable {
    /// What the listener put in by hand; it plays first.
    let queued: [RemoteSong]
    let following: [RemoteSong]
    /// `From “Boat songs”`; `nil` when it isn't a playlist.
    let heading: String?
}

struct RemotePlaylist: Encodable, Equatable {
    let id: Int64
    let name: String
    /// `12 songs, 48 min`
    let length: String
    /// Band, stripe and shell of the cassette, as `#ff2e88`.
    let colours: [String]
    /// Whether it has a key on the first page.
    let hasKey: Bool
    /// `false` for one that fills itself by a rule.
    let takesSongs: Bool
    /// Whether the song asked about is in it; `nil` when none was asked about.
    var hasSong: Bool?
}

struct RemotePlaylistSongs: Encodable, Equatable {
    let id: Int64
    let name: String
    let length: String
    let songs: [RemoteSong]
    /// Where to go on asking; `nil` at the end.
    let next: Int?
}

struct RemoteFound: Encodable, Equatable {
    let heading: String
    let songs: [RemoteSong]
}

/// Something the phone wants done.
enum RemoteCommand: Equatable {
    case play, pause, toggle, next, previous, mute
    case seek(Double)
    case volume(Int)
    case shuffle(Bool)
    case repeats(RepeatMode)
    /// A song of the queue.
    case jump(UUID)
    case playPlaylist(Int64, place: Int?, shuffled: Bool)
    /// A song out of what a search found, with the others behind it.
    case playFound(song: Int64, search: String)
    case playNext(Int64)
    case enqueue(Int64)
    case add(song: Int64, playlist: Int64)
    case favourite(Int64, Bool)
    case preset(String)
    case band(Int, Double)
    /// A key on the first page for a playlist, or none.
    case key(playlist: Int64, Bool)
}

extension RemoteCommand: Decodable {
    private enum CodingKeys: String, CodingKey {
        case action = "do", target = "to", isOn = "on"
        case song, playlist, place, shuffled, search, key, name, band
    }

    private typealias Values = KeyedDecodingContainer<CodingKeys>

    /// The keys that say everything by their name.
    private static let plain: [String: RemoteCommand] = [
        "play": .play, "pause": .pause, "toggle": .toggle, "next": .next, "previous": .previous, "mute": .mute,
    ]

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let action = try values.decode(String.self, forKey: .action)
        guard let command = try Self.plain[action]
            ?? Self.setting(action, values) ?? Self.playing(action, values) ?? Self.keeping(action, values)
        else {
            throw DecodingError.dataCorruptedError(
                forKey: .action, in: values, debugDescription: "MacAMP can't do “\(action)”"
            )
        }
        self = command
    }

    /// How it plays.
    private static func setting(_ action: String, _ values: Values) throws -> RemoteCommand? {
        switch action {
        case "seek": try .seek(values.decode(Double.self, forKey: .target))
        case "volume": try .volume(values.decode(Int.self, forKey: .target))
        case "shuffle": try .shuffle(values.decode(Bool.self, forKey: .isOn))
        case "repeat": try .repeats(values.decode(RepeatMode.self, forKey: .target))
        case "preset": try .preset(values.decode(String.self, forKey: .name))
        case "band":
            try .band(values.decode(Int.self, forKey: .band), values.decode(Double.self, forKey: .target))
        default: nil
        }
    }

    /// What plays, now or next.
    private static func playing(_ action: String, _ values: Values) throws -> RemoteCommand? {
        switch action {
        case "jump": try .jump(values.decode(UUID.self, forKey: .key))
        case "playPlaylist":
            try .playPlaylist(
                values.decode(Int64.self, forKey: .playlist),
                place: values.decodeIfPresent(Int.self, forKey: .place),
                shuffled: values.decodeIfPresent(Bool.self, forKey: .shuffled) ?? false
            )
        case "playFound":
            try .playFound(
                song: values.decode(Int64.self, forKey: .song), search: values.decode(String.self, forKey: .search)
            )
        case "playNext": try .playNext(values.decode(Int64.self, forKey: .song))
        case "enqueue": try .enqueue(values.decode(Int64.self, forKey: .song))
        default: nil
        }
    }

    /// What stays after the music is over.
    private static func keeping(_ action: String, _ values: Values) throws -> RemoteCommand? {
        switch action {
        case "add":
            try .add(
                song: values.decode(Int64.self, forKey: .song), playlist: values.decode(Int64.self, forKey: .playlist)
            )
        case "favourite":
            try .favourite(values.decode(Int64.self, forKey: .song), values.decode(Bool.self, forKey: .isOn))
        case "key":
            try .key(playlist: values.decode(Int64.self, forKey: .playlist), values.decode(Bool.self, forKey: .isOn))
        default: nil
        }
    }
}
