import Foundation
@testable import MacAMP
import Persistence
import Services
import Testing
import ViewModels

@Suite("Library screens")
struct LibraryScreensTests {
    @Test("the order of the albums can be written down and read back", arguments: AlbumBrowseOrder.Key.allCases)
    func albumOrder(key: AlbumBrowseOrder.Key) {
        for direction in [SortDirection.ascending, .descending] {
            let order = AlbumBrowseOrder(key, direction)
            #expect(AlbumBrowseOrder(token: order.token) == order)
        }
    }

    @Test("an order nobody knows is no order", arguments: [nil, "", "added", "size.ascending", "title.up", "a.b.c"])
    func unknownOrder(token: String?) {
        #expect(AlbumBrowseOrder(token: token) == nil)
    }

    @Test("titles start at A, dates with the newest")
    func startOfAnOrder() {
        #expect(AlbumBrowseOrder.start(.title) == .title(.ascending))
        #expect(AlbumBrowseOrder.start(.added) == .newestFirst)
        #expect(AlbumBrowseOrder.start(.year) == .year(.descending))
    }

    @Test("favourites are narrowed by genre and by any part of title, artist or album")
    func favourites() {
        let songs = [
            TrackRecord(id: 1, filePath: "/1", title: "Hélène", artistName: "Roch", genre: "Pop"),
            TrackRecord(id: 2, filePath: "/2", title: "Night", artistName: "Tamsin", albumTitle: "Ledger"),
            TrackRecord(id: 3, filePath: "/3", title: "Щурците", genre: "Rock"),
        ]
        func ids(_ genre: GenreFilter = .all, _ text: String = "") -> [Int64?] {
            FavouritesFilter(genre: genre, text: text).songs(of: songs).map(\.id)
        }

        #expect(ids() == [1, 2, 3])
        #expect(ids(.all, "  ") == [1, 2, 3])
        #expect(ids(.all, "helen") == [1])
        #expect(ids(.all, " edge ") == [2])
        #expect(ids(.all, "щур") == [3])
        #expect(ids(.untagged) == [2])
        #expect(ids(.genre("Rock")) == [3])
        #expect(ids(.genre("Rock"), "night").isEmpty)
    }

    @Test("the first of the busiest hours is the one that is lit")
    func busiest() {
        #expect(ListeningBar.busiest([0, 3, 7, 7, 1]) == 2)
        #expect(ListeningBar.busiest([0, 0]) == nil)
        #expect(ListeningBar.busiest([]) == nil)
    }

    @Test("an hour is written the way the listener's region writes it")
    func hours() {
        let british = Locale(identifier: "en_GB")
        #expect([0, 9, 22].map { ClockHour.name($0, locale: british) } == ["0:00", "9:00", "22:00"])
        let american = Locale(identifier: "en_US")
        let names = [0, 9, 22].map { ClockHour.name($0, locale: american).filter { !$0.isWhitespace } }
        #expect(names == ["12AM", "9AM", "10PM"])
    }

    @Test("the month detailed history begins with is written out")
    func horizonMonth() {
        #expect(StatsValueFormat.month("2024-12", locale: Locale(identifier: "en_GB")) == "December 2024")
        #expect(StatsValueFormat.month("soon") == "soon")
    }

    @Test("the album tab is only there where an album can be picked")
    @MainActor
    func panelTabs() throws {
        let suite = "panel-tabs-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let nav = NavigationModel(
            store: SidebarSelectionStore(profileId: 1, suiteName: suite),
            nowPlaying: NowPlayingState(defaults: defaults)
        )
        nav.sidebar = .fixed(.albums)
        #expect(nav.panelTabs == [.lyrics, .about])

        nav.pickAlbum(3)
        #expect(nav.panelTabs.contains(.album) && nav.shownPanelTab == .album)

        nav.sidebar = .fixed(.stats)
        #expect(nav.panelTabs == [.lyrics, .about] && nav.shownPanelTab == .lyrics)
    }
}

@Suite("Playing a playlist")
@MainActor
struct PlaylistActionsTests {
    private let environment = AppEnvironment.preview()
    private let playlist = PlaylistRecord(id: 7, name: "Drive")

    private func songs(_ ids: [Int64]) -> [TrackRecord] {
        ids.map { TrackRecord(id: $0, filePath: "/\($0).flac", title: "Song \($0)", duration: 600) }
    }

    private var queued: [Int64] {
        environment.coordinator.queue.compactMap(\.trackID)
    }

    @Test("what does not fit on the cassette is only played when it is asked for")
    func cut() {
        // Two songs of ten minutes on each side, one left over.
        let tape = Tape(lengths: Array(repeating: 600, count: 5), on: .sides(seconds: 1380))

        #expect(PlaylistActions.cut(tape, from: 0).songs == 0 ..< 4)
        #expect(PlaylistActions.cut(tape, from: 3).start == 3)
        #expect(PlaylistActions.cut(tape, from: 4).songs == 4 ..< 5)
        #expect(PlaylistActions.cut(tape, from: 4).start == 0)
    }

    @Test("a new order reaches the player without stopping the song")
    func newOrder() {
        let actions = PlaylistActions(environment: environment)
        actions.start(songs([1, 2, 3]), of: playlist, at: 1, shuffled: false)

        actions.refit(from: [1, 2, 3], to: songs([3, 2, 1]), of: 7)

        #expect(queued == [3, 2, 1])
        #expect(environment.coordinator.current?.trackID == 2)
    }

    @Test("a longer cassette brings its songs along, a shorter one takes them away")
    func otherCassette() {
        let actions = PlaylistActions(environment: environment)
        actions.start(songs([1, 2]), of: playlist, at: 0, shuffled: false)

        actions.refit(from: [1, 2], to: songs([1, 2, 3, 4]), of: 7)
        #expect(queued == [1, 2, 3, 4])

        actions.refit(from: [1, 2, 3, 4], to: songs([1, 3]), of: 7)
        #expect(queued == [1, 3])
    }

    @Test("a player with other songs in it is left alone")
    func otherSongs() {
        let actions = PlaylistActions(environment: environment)
        actions.start(songs([1, 3]), of: playlist, at: 0, shuffled: false)

        // Only two of the playlist's three songs were put in.
        actions.refit(from: [1, 2, 3], to: songs([3, 2, 1]), of: 7)
        #expect(queued == [1, 3])
        actions.refit(from: [1, 3], to: songs([3, 1]), of: 8)
        #expect(queued == [1, 3])
    }
}

@Suite("Queue and downloads")
@MainActor
struct QueueAndDownloadRowsTests {
    private let environment = AppEnvironment.preview()

    /// A list says before which row something was dropped, counted with the row still there.
    @Test("a waiting song lands where it was dropped", arguments: [
        (0, 3, [2, 3, 1, 4]), (0, 4, [2, 3, 4, 1]), (3, 0, [4, 1, 2, 3]), (2, 1, [1, 3, 2, 4]), (1, 2, [1, 2, 3, 4]),
    ])
    func dropped(from: Int, before: Int, order: [Int64]) {
        let queue = environment.queue
        queue.enqueueManual(contentsOf: (1 ... 4).map { TrackRef(trackID: $0, filePath: "/\($0).flac") })

        queue.dropManual(from: IndexSet(integer: from), before: before)

        #expect(queue.manualEntries.map(\.trackID) == order)
    }

    @Test("more of the history is read at the last row of each list, not before")
    func moreHistory() async throws {
        let repository = DownloadHistoryRepository(environment.database)
        // Newest first: 5 arrived, 4 failed, 3 arrived, then two that are read later.
        for number in 1 ... 5 {
            try await repository.insert(DownloadHistoryRecord(
                id: "\(number)",
                canonicalVideoID: "video-\(number)",
                filePath: "/\(number).m4a",
                audioFormat: "m4a",
                audioQuality: "best",
                sourceURL: "https://www.youtube.com/watch?v=\(number)",
                downloadedAt: Double(number),
                utcOffsetSeconds: 0,
                failureReason: number == 4 ? "offline" : nil
            ))
        }
        let history = DownloadHistoryViewModel(repository: repository, pageSize: 3)
        let store = DownloadQueueStore()
        let actions = DownloadHistoryActions(
            history: history,
            queue: DownloadsViewModel(queue: IdleDownloadQueue(), store: store)
        )
        await actions.load()
        #expect(history.entries.map(\.id) == ["5", "4", "3"])

        actions.loadMore(after: history.entries[0])
        try await Task.sleep(for: .milliseconds(100))
        #expect(history.entries.count == 3)

        actions.loadMore(after: history.entries[1])
        for _ in 0 ..< 100 where history.entries.count < 5 {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(history.entries.map(\.id) == ["5", "4", "3", "2", "1"])
    }
}

/// Takes nothing and downloads nothing.
@MainActor
final class IdleDownloadQueue: DownloadQueueing {
    var onQueueChanged: (@Sendable (DownloadQueueSnapshot) -> Void)?
    var onItemProgress: (@Sendable (UUID, DownloadState) -> Void)?

    func enqueue(urls _: [URL]) async -> EnqueueOutcome {
        .zero
    }

    func confirmPlaylist(_: UUID) async -> EnqueueOutcome {
        .zero
    }

    func cancelCurrent() {}
    func cancel(itemID _: UUID) {}
    func removePending(_: UUID) {}
    func movePending(_: UUID, to _: Int) {}
    func pause() {}
    func resume() {}
    func cancelAll() {}
}
