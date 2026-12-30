import Foundation
@testable import MacAMP
import Persistence
import Testing
import ViewModels

/// Fixture builders, kept at file scope so both suites share them without a
/// `type_body_length` breach.
private enum Fixture {
    static func track(
        _ id: Int64,
        _ title: String?,
        artist: String? = nil,
        album: String? = nil,
        genre: String? = nil,
        duration: Double? = nil,
        path: String? = nil
    ) -> TrackRecord {
        TrackRecord(
            id: id,
            filePath: path ?? "/Music/\(id).flac",
            title: title,
            artistName: artist,
            albumTitle: album,
            duration: duration,
            genre: genre
        )
    }

    static func browse(_ source: [TrackRecord], order: SongOrder = .title) -> [LibraryTrackRow] {
        LibraryBrowserRows.deriveRows(
            source: source,
            searchActive: false,
            searchResults: [],
            genre: .all,
            order: order
        ).rows
    }

    static func search(
        _ results: [TrackRecord],
        genre: GenreFilter = .all,
        order: SongOrder = .title,
        plays: [Int64: SongFacts] = [:]
    ) -> [Int64] {
        LibraryBrowserRows.deriveRows(
            source: [track(99, "Not a match")],
            searchActive: true,
            searchResults: results,
            genre: genre,
            order: order,
            plays: plays
        ).rows.map(\.id)
    }
}

@Suite("Library row derivation")
struct LibraryRowDerivationTests {
    @Test("a browsed list is drawn in the order the database gave, whatever the heading")
    func browseKeepsTheDatabaseOrder() {
        // The query sorts the WHOLE library. Sorting the loaded window again could only
        // disagree with it, and would throw away the order a folder was dragged into.
        let window = [
            Fixture.track(1, "Zephyr"),
            Fixture.track(2, "Anvil"),
            Fixture.track(3, "Marrow"),
        ]

        #expect(Fixture.browse(window).map(\.id) == [1, 2, 3])
        #expect(Fixture.browse(window, order: SongOrder(.duration, .descending)).map(\.id) == [1, 2, 3])
    }

    @Test("search results are put in order of their title, not of how well they match")
    func searchResultsAreAlphabetical() {
        let ranked = [
            Fixture.track(7, "Tidewater"),
            Fixture.track(8, "Cinder"),
            Fixture.track(9, "Harrow"),
        ]

        #expect(Fixture.search(ranked) == [8, 9, 7])
        #expect(Fixture.search(ranked, order: SongOrder(.title, .descending)) == [7, 9, 8])
    }

    @Test("every heading sorts search results, both ways, and equals run by title")
    func searchFollowsTheHeading() {
        let found = [
            Fixture.track(1, "Delta", artist: "Vera", album: "Two", duration: 90),
            Fixture.track(2, "Anvil", artist: "vera", album: "One", duration: 300),
            Fixture.track(3, "Cinder", artist: "Abel", album: "Two", duration: 200),
        ]
        let plays: [Int64: SongFacts] = [1: SongFacts(plays: 5), 3: SongFacts(plays: 9)]

        #expect(Fixture.search(found, order: SongOrder(.artist)) == [3, 2, 1])
        #expect(Fixture.search(found, order: SongOrder(.artist, .descending)) == [2, 1, 3])
        #expect(Fixture.search(found, order: SongOrder(.album)) == [2, 3, 1])
        #expect(Fixture.search(found, order: SongOrder(.duration, .descending)) == [2, 3, 1])
        #expect(Fixture.search(found, order: SongOrder(.plays, .descending), plays: plays) == [3, 1, 2])
    }

    @Test("search results without a year or a tempo stand last, both ways")
    func missingValuesStandLast() {
        var old = Fixture.track(1, "Delta")
        old.year = 1984
        var new = Fixture.track(2, "Anvil")
        new.year = 2001
        let found = [Fixture.track(3, "Aspen"), new, old]
        let facts: [Int64: SongFacts] = [1: SongFacts(bpm: 90), 2: SongFacts(bpm: 120), 3: SongFacts(plays: 4)]

        for key in [SongOrder.Key.year, .bpm] {
            #expect(Fixture.search(found, order: SongOrder(key), plays: facts) == [1, 2, 3])
            #expect(Fixture.search(found, order: SongOrder(key, .descending), plays: facts) == [2, 1, 3])
        }
    }

    @Test("numbers inside titles count as numbers")
    func numbersSortByValue() {
        let found = [
            Fixture.track(1, "Part 10"),
            Fixture.track(2, "Part 2"),
        ]

        #expect(Fixture.search(found) == [2, 1])
    }

    @Test("the genre narrows search results; a browse window is narrowed upstream")
    func genreNarrowsEachMode() {
        let mixed = [
            Fixture.track(1, "Anvil", genre: "Jazz"),
            Fixture.track(2, "Basalt", genre: "Rock"),
            Fixture.track(3, "Cinder", genre: ""),
            Fixture.track(4, "Delta"),
        ]

        #expect(Fixture.search(mixed, genre: .genre("Jazz")) == [1])
        #expect(Fixture.search(mixed, genre: .untagged) == [3, 4])

        // Browse mode: `syncSourceTracks()` already narrowed the window, so the deriver
        // passes it through untouched rather than re-filtering a window that may still
        // be the previous choice's.
        let browsed = LibraryBrowserRows.deriveRows(
            source: mixed.filter { $0.genre == "Rock" },
            searchActive: false,
            searchResults: mixed,
            genre: .genre("Jazz")
        )
        #expect(browsed.rows.map(\.id) == [2])
    }

    @Test("indexById maps every row id to its rendered position")
    func indexByIdMatchesRenderedPositions() {
        let derived = LibraryBrowserRows.deriveRows(
            source: [],
            searchActive: true,
            searchResults: [
                Fixture.track(11, "Zephyr"),
                Fixture.track(12, "Anvil"),
                Fixture.track(13, "Marrow"),
            ],
            genre: .all
        )

        #expect(derived.indexById.count == derived.rows.count)
        for (index, row) in derived.rows.enumerated() {
            #expect(derived.indexById[row.id] == index)
        }
        #expect(derived.indexById[12] == 0)
        #expect(derived.indexById[99] == nil)
    }

    @Test("untagged songs sort by the filename stem, not the full path")
    func untaggedRowsSortByFilenameStem() {
        // `TrackRecord.displayTitle`: a trimmed non-empty tag wins verbatim, otherwise
        // the stem — `lastPathComponent` minus ONE extension. So an untagged song keys on
        // "02 Dream Theater …", not on the "/Volumes/…" path around it.
        let found = [
            Fixture.track(1, "Basalt"),
            Fixture.track(2, nil, path: "/Volumes/ANDROMEDA/music/02 Dream Theater -This Dying Soul.mp3"),
            Fixture.track(3, "  Anvil  "),
            Fixture.track(4, nil, path: "/Volumes/ANDROMEDA/music/01_THE_bends.flac"),
        ]

        #expect(Fixture.search(found) == [4, 2, 3, 1])
    }
}

@Suite("Library row derivation — call sites")
struct LibraryRowCallSiteTests {
    @Test("the menu and playback read the rows on screen")
    func actionsFollowRenderedOrder() throws {
        let source = try Source.text("macOS/Sources/LibraryBrowserActions.swift")

        #expect(source.contains("shownTracks.filter { $0.id.map(ids.contains) ?? false }"))
        #expect(source.contains("derivedRows.first {"))
        // Songs picked together arrive in a playlist in the order they were listed.
        #expect(try Source.text("macOS/Sources/FolderOutlineView.swift").contains("songs: records(for: ids),"))
        // The window as loaded is not what is drawn, so nothing may act on it.
        #expect(!source.contains("sourceTracks.filter"))
        #expect(!source.contains("sourceTracks.first"))
    }

    @Test("the empty state reads the cached rows, not the computed chain")
    func emptyStateReadsDerivedRows() throws {
        let view = try Source.text("macOS/Sources/LibraryBrowserView.swift")
        let gate = try Source.text("macOS/Sources/LibraryBrowserSearch.swift")

        #expect(view.contains("if !showsTrackControls {"))
        #expect(gate.contains("!derivedRows.isEmpty || !sourceTracks.isEmpty || localSearch.isActive"))
        for source in [view, gate] {
            #expect(!source.contains("if rows.isEmpty {"))
            #expect(!source.contains("if !rows.isEmpty {"))
        }
    }

    @Test("the scroll prefetch looks a row up in O(1)")
    func prefetchUsesTheIndex() throws {
        let source = try Source.text("macOS/Sources/LibraryBrowserPagination.swift")

        #expect(source.contains("rowIndexById[row.id]"))
        #expect(!source.contains("firstIndex"))
    }
}
