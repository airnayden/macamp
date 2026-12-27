// LibraryGridModels — keyset-paginated, off-main backing models for the macOS
// Albums and Artists grids and the album/artist detail screens.
//
// Each model is `@MainActor @Observable` (its published state is read on the main
// actor by SwiftUI) but every database read runs on a detached task so the GRDB
// reader pool is never blocked from the main thread (the Task 3 QoS invariant).
// The album/artist count queries are synchronous-only on the repositories, so
// `Task.detached` is the off-main hop; results are `Sendable` records.
import Foundation
import GRDB
import Observation
import Persistence

/// One page-at-a-time stream of grid tiles, in a chosen order and optionally narrowed
/// by a filter term.
///
/// Both are part of the QUERY, not a pass over ``items``: only a page or so of a large
/// library is ever loaded. An in-memory filter misses everything past it, and an
/// in-memory sort slots each new page in between tiles already on screen.
@MainActor
@Observable
final class LibraryGridModel<Item: Identifiable & Sendable, Order: Hashable & Sendable> where Item.ID == Int64? {
    struct Query: Hashable {
        /// `""` for every row.
        var filter = ""
        var order: Order
    }

    /// Reads the page of `query` after `cursor`.
    typealias FetchPage = @Sendable (
        _ query: Query,
        _ cursor: PageCursor<String>?,
        _ limit: Int
    ) throws -> Page<Item, String>

    private(set) var items: [Item] = []
    private(set) var isLoading = false
    /// Whether a filter is in play: typed, or still the one ``items`` answers. While
    /// it is, empty ``items`` means "nothing matched" rather than "empty library".
    var isFiltering: Bool {
        !query.filter.isEmpty || !appliedQuery.filter.isEmpty
    }

    /// The order ``items`` is in, which trails a new one until its first page lands.
    var appliedOrder: Order {
        appliedQuery.order
    }

    private var query: Query
    private var appliedQuery: Query
    @ObservationIgnored private var cursor: PageCursor<String>?
    @ObservationIgnored private var hasMore = true
    /// Bumped by every first-page load, so a page still in flight for the rows it
    /// replaces is recognised as stale and dropped.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var reloadTask: Task<Void, Never>?
    @ObservationIgnored private var isRefreshing = false
    @ObservationIgnored private var refreshAgain = false
    /// The last tile that asked for the next page. See ``refresh()``.
    @ObservationIgnored private var askedAfter: Int64?
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let fetchPage: FetchPage

    init(
        order: Order,
        pageSize: Int,
        debounce: Duration = .milliseconds(250),
        fetchPage: @escaping FetchPage
    ) {
        query = Query(order: order)
        appliedQuery = Query(order: order)
        self.pageSize = pageSize
        self.debounce = debounce
        self.fetchPage = fetchPage
    }

    func loadInitial() async {
        await loadFirstPage()
    }

    /// Submits the field's text. The current tiles stay up until the answer lands;
    /// successive keystrokes coalesce into one query, and clearing skips the wait.
    func setFilter(_ text: String) {
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term != query.filter else { return }
        query.filter = term
        reload(after: term.isEmpty ? .zero : debounce)
    }

    /// Starts over from the top in `order`. The current tiles stay up meanwhile.
    func setOrder(_ order: Order) {
        guard order != query.order else { return }
        query.order = order
        reload(after: .zero)
    }

    /// Reads the loaded tiles again because the library changed. In place: as many as
    /// were loaded, so a scrolled grid stays where it is, and without ``isLoading``, so an
    /// empty one does not flicker.
    ///
    /// Calls made meanwhile become one more pass, so an import that refreshes faster than
    /// a large library reads still shows progress.
    func refresh() async {
        guard !isRefreshing else {
            refreshAgain = true
            return
        }
        isRefreshing = true
        repeat {
            refreshAgain = false
            await readLoadedTilesAgain()
        } while refreshAgain
        isRefreshing = false
        // Still last, so already on screen: that tile will not ask a second time.
        if let askedAfter, askedAfter == items.last?.id {
            await loadMore()
        }
    }

    func loadMore() async {
        guard hasMore, !isLoading, !isRefreshing, query == appliedQuery else { return }
        isLoading = true
        let requested = generation
        let page = await fetch(appliedQuery, after: cursor, limit: pageSize)
        // A stale page leaves `isLoading` to the first-page load that superseded it.
        guard requested == generation else { return }
        items.append(contentsOf: page?.items ?? [])
        finishLoading(page)
    }

    func loadMoreIfLast(_ item: Item) {
        guard item.id == items.last?.id else { return }
        askedAfter = item.id
        Task { await loadMore() }
    }

    private func readLoadedTilesAgain() async {
        // A new filter or order is on its way: answer that one, from the top.
        guard query == appliedQuery else { return await loadFirstPage() }
        // Drops a page in flight, so that one is read here as well.
        let loaded = items.count + (isLoading ? pageSize : 0)
        generation += 1
        let requested = generation
        let page = await fetch(appliedQuery, after: nil, limit: max(loaded, pageSize))
        guard requested == generation else { return }
        guard let page else {
            isLoading = false
            return
        }
        items = page.items
        finishLoading(page)
    }

    private func reload(after delay: Duration) {
        reloadTask?.cancel()
        reloadTask = Task {
            if delay > .zero {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled else { return }
            await loadFirstPage()
        }
    }

    private func loadFirstPage() async {
        isLoading = true
        generation += 1
        let requested = generation
        let submitted = query
        let page = await fetch(submitted, after: nil, limit: pageSize)
        guard requested == generation else { return }
        items = page?.items ?? []
        appliedQuery = submitted
        finishLoading(page)
    }

    private func finishLoading(_ page: Page<Item, String>?) {
        cursor = page?.nextCursor
        hasMore = page?.hasMore ?? false
        isLoading = false
    }

    private func fetch(
        _ query: Query,
        after cursor: PageCursor<String>?,
        limit: Int
    ) async -> Page<Item, String>? {
        let fetchPage = fetchPage
        return await Task.detached { try? fetchPage(query, cursor, limit) }.value
    }
}

/// Albums with their track counts.
typealias AlbumsBrowserModel = LibraryGridModel<AlbumWithTrackCount, AlbumBrowseOrder>

extension AlbumsBrowserModel {
    convenience init(repository: AlbumRepository, profileId: Int64 = ProfileRecord.guestID, pageSize: Int = 80) {
        self.init(order: .title(.ascending), pageSize: pageSize) { query, cursor, limit in
            try repository.albumsWithTrackCounts(
                profileId: profileId,
                titleFilter: query.filter,
                order: query.order,
                after: cursor,
                limit: limit
            )
        }
    }
}

/// Artists with their album counts, by name.
typealias ArtistsBrowserModel = LibraryGridModel<ArtistWithAlbumCount, SortDirection>

extension ArtistsBrowserModel {
    convenience init(repository: ArtistRepository, profileId: Int64 = ProfileRecord.guestID, pageSize: Int = 100) {
        self.init(order: .ascending, pageSize: pageSize) { query, cursor, limit in
            try repository.artistsWithAlbumCounts(
                profileId: profileId,
                nameFilter: query.filter,
                direction: query.order,
                after: cursor,
                limit: limit
            )
        }
    }
}

/// The albums credited to one artist, keyset-paginated ascending by title.
@MainActor
@Observable
final class ArtistAlbumsModel {
    private(set) var albums: [AlbumRecord] = []
    private(set) var isLoading = false

    private var cursor: PageCursor<String>?
    private var hasMore = true
    private let repository: AlbumRepository
    private let artistId: Int64
    private let pageSize: Int
    private let profileId: Int64

    init(repository: AlbumRepository, artistId: Int64, profileId: Int64 = ProfileRecord.guestID, pageSize: Int = 80) {
        self.repository = repository
        self.artistId = artistId
        self.profileId = profileId
        self.pageSize = pageSize
    }

    func loadInitial() async {
        isLoading = true
        let repo = repository
        let limit = pageSize
        let artist = artistId
        let profileId = profileId
        let page = await Task.detached {
            try? repo.albumsByArtist(profileId: profileId, artistId: artist, after: nil, limit: limit)
        }.value
        if let page {
            albums = page.items
            cursor = page.nextCursor
            hasMore = page.hasMore
        } else {
            hasMore = false
        }
        isLoading = false
    }

    func loadMore() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        let repo = repository
        let after = cursor
        let limit = pageSize
        let artist = artistId
        let profileId = profileId
        let page = await Task.detached {
            try? repo.albumsByArtist(profileId: profileId, artistId: artist, after: after, limit: limit)
        }.value
        if let page {
            albums.append(contentsOf: page.items)
            cursor = page.nextCursor
            hasMore = page.hasMore
        } else {
            hasMore = false
        }
        isLoading = false
    }

    func loadMoreIfLast(_ album: AlbumRecord) {
        guard album.id == albums.last?.id else { return }
        Task { await loadMore() }
    }
}

/// The tracks on one album, loaded off-main and ordered by `(trackNumber, title)`.
/// A single album's track set is naturally bounded, so it is fetched in one read.
@MainActor
@Observable
final class AlbumTracksModel {
    private(set) var tracks: [TrackRecord] = []
    private(set) var isLoading = true

    private let writer: any DatabaseWriter
    private let album: AlbumRecord

    init(writer: any DatabaseWriter, album: AlbumRecord) {
        self.writer = writer
        self.album = album
    }

    func load() async {
        isLoading = true
        let writer = writer
        let album = album
        let loaded = await Task.detached {
            (try? writer.read { db in try album.tracks.fetchAll(db) }) ?? []
        }.value
        tracks = loaded.sorted { ($0.trackNumber ?? 0, $0.title ?? "") < ($1.trackNumber ?? 0, $1.title ?? "") }
        isLoading = false
    }
}
