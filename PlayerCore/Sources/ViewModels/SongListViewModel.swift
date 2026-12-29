// SongListViewModel — the song list's window onto the whole library.
//
// Sorting happens in the database, over every song the profile can see, so "most played
// first" means the library's most played and not the most played of the rows that happen
// to be loaded. One instance per genre and order; a new choice gets a new model, and the
// old one keeps its rows on screen until the new one has read its first page.
import Foundation
import Observation
import Persistence

@MainActor
@Observable
public final class SongListViewModel {
    public private(set) var tracks: [TrackRecord] = []
    public private(set) var isLoading = false
    public private(set) var hasMore = true
    /// `nil` until the first count has landed.
    public private(set) var totals: SongTotals?

    public let genre: GenreFilter
    public let order: SongOrder
    public let profileId: Int64

    @ObservationIgnored private let repository: any SongListReading
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private var cursor: SongCursor?

    /// The most songs "Play all" puts in the queue, which is also as many as the saved
    /// playback state keeps.
    public static let queueLimit = 20000

    public init(
        repository: any SongListReading,
        profileId: Int64,
        genre: GenreFilter = .all,
        order: SongOrder = .title,
        pageSize: Int = 100
    ) {
        self.repository = repository
        self.profileId = profileId
        self.genre = genre
        self.order = order
        self.pageSize = max(1, pageSize)
    }

    /// Reads the list from the top, as deep as it had been read before (and at least
    /// `minimum` songs), so a refresh in the middle of a long scroll does not pull the
    /// rows out from under the listener.
    public func load(minimum: Int = 0) async throws {
        isLoading = true
        defer { isLoading = false }
        let depth = max(pageSize, tracks.count, minimum)
        let page = try await repository.songs(
            profileId: profileId, genre: genre.queryArgument, order: order, after: nil, limit: depth
        )
        try Task.checkCancellation()
        tracks = page.songs
        cursor = page.nextCursor
        hasMore = page.nextCursor != nil
        totals = try await repository.songTotals(profileId: profileId, genre: genre.queryArgument)
    }

    public func loadMore() async throws {
        guard hasMore, !isLoading, let cursor else { return }
        isLoading = true
        defer { isLoading = false }
        let page = try await repository.songs(
            profileId: profileId, genre: genre.queryArgument, order: order, after: cursor, limit: pageSize
        )
        tracks.append(contentsOf: page.songs)
        self.cursor = page.nextCursor
        hasMore = page.nextCursor != nil
    }

    /// Every song of the list in its order, for playing all of it.
    public func everySong() async throws -> [TrackRecord] {
        guard hasMore else { return tracks }
        return try await repository.songs(
            profileId: profileId, genre: genre.queryArgument, order: order, after: nil, limit: Self.queueLimit
        ).songs
    }
}
