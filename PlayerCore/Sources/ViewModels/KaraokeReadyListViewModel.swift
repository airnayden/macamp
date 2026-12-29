// KaraokeReadyListViewModel — the songs of the active profile that have a karaoke version,
// and the filter over them.
//
// A `KaraokeReadyStore` knows the files that are ready; this finds the songs they belong to.
// Reads run off the main actor. The view calls `load(paths:)` again whenever the ready set,
// the library or the profile changes.
import Foundation
import GRDB
import Observation
import Persistence

/// A narrow read seam for paging the profile-scoped karaoke-ready tracks. The
/// production conformer is ``TrackRepository`` (wrapping its concrete
/// `tracksByPaths`); tests inject a fake. Deliberately NOT a
/// `TrackRepositoryProviding` requirement (Task 5 keeps `tracksByPaths`
/// concrete-only) — only this view model needs the seam.
public protocol KaraokeReadyPaging: Sendable {
    func readyTracks(
        profileId: Int64,
        paths: [String],
        after cursor: PageCursor<String>?,
        limit: Int
    ) throws -> [ProfileScopedTrack]
}

extension TrackRepository: KaraokeReadyPaging {
    public func readyTracks(
        profileId: Int64,
        paths: [String],
        after cursor: PageCursor<String>?,
        limit: Int
    ) throws -> [ProfileScopedTrack] {
        try tracksByPaths(profileId: profileId, paths: paths, after: cursor, limit: limit)
    }
}

/// The karaoke-ready songs of the active profile, by title.
///
/// All of them are read, page by page: a karaoke version takes minutes to make, so there are
/// never very many, and ``searchQuery`` has to find a song wherever it is in the list.
@MainActor
@Observable
public final class KaraokeReadyListViewModel {
    /// Every ready song, ordered by `(sortTitle, id)`.
    public private(set) var tracks: [ProfileScopedTrack] = []
    /// Whether the list was read at least once, so an empty one is known to be empty.
    public private(set) var hasLoaded = false

    /// The user's filter text. An empty or whitespace-only query shows every row; otherwise
    /// ``filteredRows`` keeps only rows whose title or artist contains it. Assigning it
    /// re-derives ``filteredRows`` (equality-guarded), so binding a search field straight to
    /// it is enough.
    public var searchQuery: String = "" {
        didSet { applyFilter() }
    }

    /// ``tracks`` filtered by ``searchQuery`` — the surface the list binds to.
    public private(set) var filteredRows: [ProfileScopedTrack] = []

    @ObservationIgnored private let repository: any KaraokeReadyPaging
    @ObservationIgnored private let pageSize: Int

    /// The profile the list is scoped to (Guest by default). Re-assigned by the view on a
    /// profile switch before it calls ``load(paths:)`` again.
    @ObservationIgnored public var activeProfileId: Int64

    public init(
        repository: any KaraokeReadyPaging,
        pageSize: Int = 500,
        activeProfileId: Int64 = ProfileRecord.guestID
    ) {
        self.repository = repository
        self.pageSize = max(1, pageSize)
        self.activeProfileId = activeProfileId
    }

    /// Reads the songs of `paths`. The rows on screen stay until all of the new ones are
    /// here, and a call that was cancelled leaves them alone.
    public func load(paths: [String]) async throws {
        var found: [ProfileScopedTrack] = []
        var cursor: PageCursor<String>?
        repeat {
            let page = try await fetchPage(of: paths, after: cursor)
            try Task.checkCancellation()
            found += page
            cursor = nextCursor(after: page)
        } while cursor != nil
        tracks = found
        hasLoaded = true
        applyFilter()
    }

    /// The comparison is the one Finder uses, so "beyonce" finds "Beyoncé". An unchanged
    /// result is not assigned again, which would draw the list anew.
    private func applyFilter() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let next: [ProfileScopedTrack] = if query.isEmpty {
            tracks
        } else {
            tracks.filter { row in
                (row.track.title ?? "").localizedStandardContains(query)
                    || (row.track.artistName ?? "").localizedStandardContains(query)
            }
        }
        guard next != filteredRows else { return }
        filteredRows = next
    }

    private func fetchPage(
        of paths: [String],
        after cursor: PageCursor<String>?
    ) async throws -> [ProfileScopedTrack] {
        let repository = repository
        let pageSize = pageSize
        let profileId = activeProfileId
        return try await Task.detached {
            try repository.readyTracks(profileId: profileId, paths: paths, after: cursor, limit: pageSize)
        }.value
    }

    /// A full page goes on after its last row; a short one is the last.
    private func nextCursor(after page: [ProfileScopedTrack]) -> PageCursor<String>? {
        guard page.count >= pageSize, let last = page.last else { return nil }
        return PageCursor(key: last.track.sortTitle ?? "", id: last.track.id ?? 0)
    }
}
