// LibraryBrowserRows — the cached row pipeline behind ``LibraryBrowserView``.
//
// The rows are derived ONCE per change into `derivedRows` + `rowIndexById` — the
// ``FolderOutlineViewModel/rebuildRows()`` pattern — and every render-time reader
// consumes the cached arrays. Deriving them inside `body` re-ran the whole chain on
// every SwiftUI evaluation and on every scroll probe.
//
// Who sorts: the song list arrives in the order of its heading straight from the
// database, over the whole library, so it is drawn as it comes. Search results arrive
// ranked by how well they match and are sorted here, by the same heading.
//
// A separate file from `LibraryBrowserView.swift` / `LibraryBrowserActions.swift`
// purely to keep all three sources inside the SwiftLint file-length budget. Members are
// internal because the sibling view files invoke them.
import Foundation
import Persistence
import SwiftUI
import ViewModels

/// The pure derivation behind ``LibraryBrowserView``'s row cache.
///
/// A caseless enum so the whole pipeline is reachable from `macampMacTests` without
/// standing up a view — the ``FolderReorderPolicy`` precedent.
enum LibraryBrowserRows {
    /// Derives the rows the browser renders, plus an O(1) row-id → position index.
    ///
    /// 1. ranked search results while the in-view field holds a term, the paged browse
    ///    window otherwise;
    /// 2. the genre, applied **client-side to search results only**. A browse window is
    ///    already narrowed by its query; re-applying it here would narrow a *stale*
    ///    window in the frame between a choice and its reload landing;
    /// 3. the ``LibraryTrackRow`` projection;
    /// 4. for search results, the order of the chosen heading.
    ///
    /// `indexById` keeps the FIRST position of each id — ids collide only for rows whose
    /// `TrackRecord.id` is nil, where ``LibraryTrackRow/id`` falls back to `0`.
    static func deriveRows(
        source: [TrackRecord],
        searchActive: Bool,
        searchResults: [TrackRecord],
        genre: GenreFilter,
        order: SongOrder = .title,
        plays: [Int64: SongFacts] = [:]
    ) -> (rows: [LibraryTrackRow], indexById: [Int64: Int]) {
        let tracks = searchActive
            ? sorted(searchResults.filter { matches(genre, $0) }, by: order, plays: plays)
            : source
        let rows = tracks.map { LibraryTrackRow(track: $0) }
        var indexById: [Int64: Int] = [:]
        indexById.reserveCapacity(rows.count)
        for (index, row) in rows.enumerated() where indexById[row.id] == nil {
            indexById[row.id] = index
        }
        return (rows, indexById)
    }

    /// Sorts loaded songs by a heading; equals run by title, whichever way the heading runs.
    static func sorted(
        _ tracks: [TrackRecord],
        by order: SongOrder,
        plays: [Int64: SongFacts] = [:]
    ) -> [TrackRecord] {
        tracks.sorted { left, right in
            let hasLeft = hasValue(left, order.key, plays)
            if hasLeft != hasValue(right, order.key, plays) { return hasLeft }
            let result = compare(left, right, by: order.key, plays)
            if result != .orderedSame {
                return (result == .orderedAscending) == (order.direction == .ascending)
            }
            let byTitle = compare(left.displayTitle, right.displayTitle)
            guard byTitle != .orderedSame else { return (left.id ?? 0) < (right.id ?? 0) }
            let turned = order.key == .title && order.direction == .descending
            return (byTitle == .orderedAscending) != turned
        }
    }

    private static func compare(
        _ left: TrackRecord,
        _ right: TrackRecord,
        by key: SongOrder.Key,
        _ facts: [Int64: SongFacts]
    ) -> ComparisonResult {
        switch key {
        case .title: .orderedSame
        case .artist: compare(left.artistName ?? "", right.artistName ?? "")
        case .album: compare(left.albumTitle ?? "", right.albumTitle ?? "")
        case .genre: compare(left.genre ?? "", right.genre ?? "")
        case .year: compare(left.year ?? 0, right.year ?? 0)
        case .bpm: compare(tempo(left, facts) ?? 0, tempo(right, facts) ?? 0)
        case .plays: compare(played(left, facts), played(right, facts))
        case .duration: compare(left.duration ?? 0, right.duration ?? 0)
        }
    }

    private static func played(_ track: TrackRecord, _ plays: [Int64: SongFacts]) -> Int {
        track.id.flatMap { plays[$0]?.plays } ?? 0
    }

    private static func tempo(_ track: TrackRecord, _ facts: [Int64: SongFacts]) -> Double? {
        track.id.flatMap { facts[$0]?.bpm }
    }

    /// Songs without a genre, a year or a tempo go to the end whichever way the rest runs,
    /// as in ``SongOrder``'s query.
    private static func hasValue(_ track: TrackRecord, _ key: SongOrder.Key, _ facts: [Int64: SongFacts]) -> Bool {
        switch key {
        case .genre: !(track.genre ?? "").isEmpty
        case .year: (track.year ?? 0) != 0
        case .bpm: (tempo(track, facts) ?? 0) != 0
        case .title, .artist, .album, .plays, .duration: true
        }
    }

    /// As the Finder sorts names, except that names differing only in capitals are equal:
    /// "Vera" and "vera" are one artist, and their songs belong together.
    private static func compare(_ left: String, _ right: String) -> ComparisonResult {
        left.compare(right, options: [.caseInsensitive, .numeric, .widthInsensitive], locale: .current)
    }

    private static func compare<Value: Comparable>(_ left: Value, _ right: Value) -> ComparisonResult {
        left == right ? .orderedSame : left < right ? .orderedAscending : .orderedDescending
    }

    private static func matches(_ genre: GenreFilter, _ track: TrackRecord) -> Bool {
        switch genre {
        case .all: true
        case .untagged: track.genre == nil || (track.genre ?? "").isEmpty
        case let .genre(name): track.genre == name
        }
    }
}

// MARK: - Rebuild

extension LibraryBrowserView {
    /// Recomputes ``derivedRows`` / ``rowIndexById`` from the current window.
    ///
    /// Every path that can change the rendered list calls this exactly once:
    /// ``syncSourceTracks()`` (initial load, reload, next page, folder drag), the genre,
    /// BOTH halves of the search model's state (`showsResults` and `results` — entering
    /// search and a later query landing are separate events), and the sort order.
    ///
    /// Nothing that varies per RENDER may be read here: hearts, availability badges,
    /// karaoke row state, the now-playing highlight and the selection are all resolved at
    /// render time from `row.track`, never baked into a row.
    func rebuildDerivedRows() {
        let derived = LibraryBrowserRows.deriveRows(
            source: sourceTracks,
            searchActive: localSearch.showsResults,
            searchResults: localSearch.results,
            genre: selectedGenre,
            order: order,
            plays: marks.facts.facts
        )
        derivedRows = derived.rows
        rowIndexById = derived.indexById
        loadFacts(for: derivedRows.map(\.track))
    }

    /// Reads plays and lyrics marks for the songs that do not have theirs yet. A search
    /// sorted by plays or tempo has to be put in order again once they are known.
    func loadFacts(for tracks: [TrackRecord]) {
        let known = marks.facts.facts
        let missing = tracks.compactMap(\.id).filter { known[$0] == nil }
        guard !missing.isEmpty else { return }
        Task {
            await marks.facts.load(missing)
            guard localSearch.showsResults, order.key.needsFacts, marks.facts.facts.count > known.count else { return }
            rebuildDerivedRows()
        }
    }
}

extension SongOrder.Key {
    /// Sorts by something that is read after the songs themselves.
    var needsFacts: Bool {
        self == .plays || self == .bpm
    }
}
