// SearchChoice — one thing the search panel offers, and the groups they come in.
import Foundation
import Lyrics
import Persistence
import Services

struct SearchChoice: Identifiable {
    enum Kind {
        case song(TrackRecord)
        case artist(ArtistRecord)
        case album(AlbumRecord, artist: String?)
        case playlist(PlaylistRecord)
        /// A song that sings what was looked for.
        case line(LyricsHit)
        case command(SearchCommand)
    }

    let kind: Kind

    /// Stable while more is typed, so the picked row does not jump. Also what the UI tests
    /// know a row by.
    var id: String {
        switch kind {
        case let .song(track): "song.\(track.id ?? 0)"
        case let .artist(artist): "artist.\(artist.id ?? 0)"
        case let .album(album, _): "album.\(album.id ?? 0)"
        case let .playlist(playlist): "playlist.\(playlist.id ?? 0)"
        case let .line(hit): "line.\(hit.id)"
        case let .command(command): "command.\(command.id)"
        }
    }
}

struct SearchGroup: Identifiable {
    enum Kind: String {
        case songs, places, lyrics, commands
    }

    let kind: Kind
    let choices: [SearchChoice]

    var id: Kind {
        kind
    }
}

/// What a search found besides songs, which come from the library's own song search.
struct SearchAnswers {
    var artists: [ArtistRecord] = []
    var albums: [(album: AlbumRecord, artist: String?)] = []
    var playlists: [PlaylistRecord] = []
    var lines: [LyricsHit] = []
}

/// Puts together what the panel shows, a few of each kind: whoever wants more than a glance
/// opens the list.
enum SearchGroups {
    static let songs = 5
    static let ofAKind = 2
    static let lines = 3
    static let commands = 3
    /// Where there is nothing else to show.
    static let onlyCommands = 6

    static func make(songs: [TrackRecord], answers: SearchAnswers, commands: [SearchCommand]) -> [SearchGroup] {
        let places = answers.artists.prefix(ofAKind).map { SearchChoice(kind: .artist($0)) }
            + answers.albums.prefix(ofAKind).map { SearchChoice(kind: .album($0.album, artist: $0.artist)) }
            + answers.playlists.prefix(ofAKind).map { SearchChoice(kind: .playlist($0)) }
        let isAlone = songs.isEmpty && places.isEmpty && answers.lines.isEmpty
        let offered = commands.prefix(isAlone ? onlyCommands : Self.commands)
        let groups = [
            SearchGroup(kind: .songs, choices: songs.prefix(Self.songs).map { SearchChoice(kind: .song($0)) }),
            SearchGroup(kind: .places, choices: places),
            SearchGroup(kind: .lyrics, choices: answers.lines.prefix(lines).map { SearchChoice(kind: .line($0)) }),
            SearchGroup(kind: .commands, choices: offered.map { SearchChoice(kind: .command($0)) }),
        ]
        return groups.filter { !$0.choices.isEmpty }
    }

    /// The names that begin with the words looked for before those that only contain them;
    /// otherwise as they came.
    static func bestFirst<Item>(_ items: [Item], for text: String, name: (Item) -> String?) -> [Item] {
        guard let first = text.searchWords.first else { return items }
        let begins = items.map { name($0)?.searchWords.first?.hasPrefix(first) ?? false }
        let ranked = zip(items, begins)
        return ranked.filter(\.1).map(\.0) + ranked.filter { !$0.1 }.map(\.0)
    }

    /// The row `step` further along, stopping at both ends.
    static func neighbour(of id: String?, by step: Int, in groups: [SearchGroup]) -> String? {
        let ids = groups.flatMap(\.choices).map(\.id)
        guard let id, let index = ids.firstIndex(of: id) else { return ids.first }
        return ids[min(max(index + step, 0), ids.count - 1)]
    }
}
