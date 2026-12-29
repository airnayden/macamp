import Foundation
import Lyrics
@testable import MacAMP
import Persistence
import Testing

@Suite("What the search panel shows")
struct SearchGroupsTests {
    private func song(_ id: Int64) -> TrackRecord {
        TrackRecord(id: id, filePath: "/\(id).flac", title: "Song \(id)")
    }

    private func command(_ id: String, _ title: String = "", _ detail: String = "") -> SearchCommand {
        SearchCommand(id, "\(title)", "\(detail)") {}
    }

    private func ids(_ groups: [SearchGroup]) -> [[String]] {
        groups.map { $0.choices.map(\.id) }
    }

    @Test("a few of each kind, in the same order every time, and no empty groups")
    func groups() {
        let answers = SearchAnswers(
            artists: (1 ... 3).map { ArtistRecord(id: $0, sortName: "") },
            albums: (1 ... 3).map { (album: AlbumRecord(id: $0), artist: nil) },
            playlists: [PlaylistRecord(id: 9, name: "Drive")],
            lines: []
        )
        let groups = SearchGroups.make(
            songs: (1 ... 8).map(song),
            answers: answers,
            commands: ["a", "b", "c", "d"].map { command($0) }
        )

        #expect(groups.map(\.kind) == [.songs, .places, .commands])
        #expect(ids(groups) == [
            ["song.1", "song.2", "song.3", "song.4", "song.5"],
            ["artist.1", "artist.2", "album.1", "album.2", "playlist.9"],
            ["command.a", "command.b", "command.c"],
        ])
    }

    @Test("where nothing else was found there is room for more commands")
    func commandsAlone() {
        let commands = (1 ... 9).map { command("\($0)") }
        let groups = SearchGroups.make(songs: [], answers: SearchAnswers(), commands: commands)

        #expect(groups.map(\.choices.count) == [SearchGroups.onlyCommands])
        #expect(SearchGroups.make(songs: [], answers: SearchAnswers(), commands: []).isEmpty)
    }

    @Test("names that begin with the words come before those that contain them")
    func bestFirst() {
        let names: [String?] = ["The Night Pool", nil, "Night Pool", "Ünight", "nightfall"]

        #expect(SearchGroups.bestFirst(names, for: "NIGHT") { $0 }
            == ["Night Pool", "nightfall", "The Night Pool", nil, "Ünight"])
        #expect(SearchGroups.bestFirst(names, for: " ") { $0 } == names)
    }

    @Test("the arrow keys go through all groups and stop at both ends")
    func neighbours() {
        let groups = SearchGroups.make(
            songs: [song(1), song(2)],
            answers: SearchAnswers(),
            commands: [command("a")]
        )

        #expect(SearchGroups.neighbour(of: nil, by: 1, in: groups) == "song.1")
        #expect(SearchGroups.neighbour(of: "song.2", by: 1, in: groups) == "command.a")
        #expect(SearchGroups.neighbour(of: "command.a", by: 1, in: groups) == "command.a")
        #expect(SearchGroups.neighbour(of: "song.1", by: -1, in: groups) == "song.1")
        #expect(SearchGroups.neighbour(of: "gone", by: 1, in: groups) == "song.1")
        #expect(SearchGroups.neighbour(of: "song.1", by: 1, in: []) == nil)
    }

    @Test("a command is found by the start of any word, by its name before its explanation")
    func commands() {
        let commands = [
            command("detail", "Late", "Start a night drive"),
            command("name", "Night drive", "Lights and road"),
            command("other", "Sound", "Bass and treble"),
        ]

        #expect(SearchCommand.matching("nig", in: commands).map(\.id) == ["name", "detail"])
        #expect(SearchCommand.matching("drive ni", in: commands).map(\.id) == ["name", "detail"])
        #expect(SearchCommand.matching("ight", in: commands).isEmpty)
    }
}

@Suite("Opening and closing the search")
@MainActor
struct SearchStateTests {
    private func navigation() throws -> (NavigationModel, () -> Void) {
        let suite = "search-state-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let nav = NavigationModel(
            store: SidebarSelectionStore(profileId: 1, suiteName: suite),
            nowPlaying: NowPlayingState(defaults: defaults)
        )
        return (nav, { defaults.removePersistentDomain(forName: suite) })
    }

    @Test("what would cover the panel goes away first")
    func opens() throws {
        let (nav, cleanUp) = try navigation()
        defer { cleanUp() }
        nav.showEQOverlay = true
        nav.showProfileOverlay = true

        nav.openSearch()

        #expect(nav.isSearchOpen && !nav.showEQOverlay && !nav.showProfileOverlay)
    }

    @Test("closing forgets the words, unless the songs found are kept as a list")
    func closes() throws {
        let (nav, cleanUp) = try navigation()
        defer { cleanUp() }
        nav.openSearch()
        nav.searchText = "neon"
        nav.closeSearch()
        #expect(nav.searchText.isEmpty && !nav.showsFoundSongs)

        nav.openSearch()
        nav.searchText = "neon"
        nav.showNowPlayingOverlay = true
        nav.listFoundSongs()
        #expect(nav.showsFoundSongs && !nav.isSearchOpen && !nav.showNowPlayingOverlay)

        nav.openSearch()
        nav.closeSearch()
        #expect(nav.searchText == "neon" && nav.showsFoundSongs)

        nav.endSearch()
        #expect(nav.searchText.isEmpty && !nav.showsFoundSongs)
    }
}
