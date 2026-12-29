import Foundation
import GRDB
import Persistence
import Testing

/// The song list's three queries: pages sorted over the whole library, totals, and the
/// plays and lyrics marks beside each row.
@Suite("SongListQueryTests")
struct SongListQueryTests {
    private let database: AppDatabase
    private let tracks: TrackRepository
    private let profile: Int64

    init() throws {
        database = try AppDatabase.makeEmpty()
        tracks = TrackRepository(database)
        profile = try #require(ProfileRepository(database).create(ProfileRecord(name: "Listener")).id)
    }

    @discardableResult
    private func add(
        _ title: String?,
        artist: String? = nil,
        album: String? = nil,
        track: Int? = nil,
        duration: Double? = nil,
        genre: String? = nil,
        plays: Int = 0
    ) throws -> Int64 {
        let record = try tracks.insert(TrackRecord(
            filePath: "/Music/\(UUID().uuidString).flac",
            title: title,
            sortTitle: title?.lowercased(),
            artistName: artist,
            albumTitle: album,
            trackNumber: track,
            duration: duration,
            genre: genre
        ))
        let id = try #require(record.id)
        if plays > 0 {
            try database.writer.write { db in
                try db.execute(
                    sql: "INSERT INTO profileTrackState (profileId, trackId, playCount) VALUES (?, ?, ?)",
                    arguments: [profile, id, plays]
                )
            }
        }
        return id
    }

    /// Reads the list page by page, the way a listener scrolls it.
    private func walk(_ order: SongOrder, genre: String? = nil, pageSize: Int = 2) async throws -> [Int64] {
        var ids: [Int64] = []
        var cursor: SongCursor?
        repeat {
            let page = try await tracks.songs(
                profileId: profile, genre: genre, order: order, after: cursor, limit: pageSize
            )
            #expect(page.songs.count <= pageSize)
            ids += page.songs.compactMap(\.id)
            cursor = page.nextCursor
            try #require(ids.count <= 1000)
        } while cursor != nil
        return ids
    }

    @Test("every order pages without skipping or repeating a song, in both directions")
    func pagesAreComplete() async throws {
        var all: Set<Int64> = []
        for index in 0 ..< 23 {
            try all.insert(add(
                ["Alder", "alder", "Ärger", "Нощен", "Zed"][index % 5],
                artist: [nil, "Odd Harbour", "odd harbour", "Линия 5"][index % 4],
                album: [nil, "Low Tide", "Vacancy"][index % 3],
                track: index % 2 == 0 ? index : nil,
                duration: index % 6 == 0 ? nil : Double(index % 4) * 60,
                plays: index % 3
            ))
        }
        for key in SongOrder.Key.allCases {
            for direction in SortDirection.allCases {
                let order = SongOrder(key, direction)
                let paged = try await walk(order, pageSize: 3)
                let whole = try await walk(order, pageSize: 100)
                #expect(paged == whole, "\(key) \(direction)")
                #expect(paged.count == all.count)
                #expect(Set(paged) == all)
            }
        }
    }

    @Test("most played covers the whole library, and equals run by title")
    func plays() async throws {
        let quiet = try add("Alder", plays: 0)
        let loud = try add("Zed", plays: 9)
        let second = try add("Birch", plays: 4)
        let alsoSecond = try add("Aspen", plays: 4)
        #expect(try await walk(SongOrder(.plays, .descending)) == [loud, alsoSecond, second, quiet])
    }

    @Test("plays belong to the profile that asks")
    func playsPerProfile() async throws {
        let song = try add("Alder", plays: 7)
        let mine = try await tracks.songFacts(profileId: profile, trackIds: [song])
        let guest = try await tracks.songFacts(profileId: ProfileRecord.guestID, trackIds: [song])
        #expect(mine[song]?.plays == 7)
        #expect(guest[song]?.plays == 0)
    }

    @Test("an artist's songs follow their albums and track numbers, whichever way artists run")
    func artistOrder() async throws {
        let late = try add("A", artist: "Night Pool", album: "Vacancy", track: 2)
        let early = try add("B", artist: "Night Pool", album: "Vacancy", track: 1)
        let first = try add("C", artist: "Night Pool", album: "Arcade", track: 5)
        let other = try add("D", artist: "Odd Harbour")
        #expect(try await walk(SongOrder(.artist)) == [first, early, late, other])
        #expect(try await walk(SongOrder(.artist, .descending)) == [other, first, early, late])
    }

    @Test("case and accents do not split the alphabet")
    func localizedText() async throws {
        let zed = try add("1", artist: "ZZ Top")
        let abba = try add("2", artist: "abba")
        let elan = try add("3", artist: "Élan")
        #expect(try await walk(SongOrder(.artist)) == [abba, elan, zed])
    }

    @Test("a song without a title comes first, by its file")
    func untitled() async throws {
        let titled = try add("Alder")
        let untitled = try add(nil)
        #expect(try await walk(.title) == [untitled, titled])
    }

    @Test("a genre narrows the pages and the totals alike")
    func genre() async throws {
        let jazz = try add("Alder", duration: 60, genre: "Jazz")
        try add("Birch", duration: 120, genre: "Rock")
        let bare = try add("Cedar", duration: 30)
        #expect(try await walk(.title, genre: "jazz") == [jazz])
        #expect(try await walk(.title, genre: "") == [bare])
        #expect(try await tracks.songTotals(profileId: profile, genre: nil) == SongTotals(count: 3, seconds: 210))
        #expect(try await tracks.songTotals(profileId: profile, genre: "Jazz") == SongTotals(count: 1, seconds: 60))
        #expect(try await tracks.songTotals(rootPath: "/Music") == SongTotals(count: 3, seconds: 210))
        #expect(try await tracks.songTotals(rootPath: "/Elsewhere") == SongTotals(count: 0, seconds: 0))
    }

    @Test("lyrics count only when some were found")
    func lyrics() async throws {
        let found = try add("Alder")
        let searched = try add("Birch")
        let never = try add("Cedar")
        try await database.writer.write { db in
            for (id, source) in [(found, "lrclib"), (searched, "none")] {
                try db.execute(sql: """
                INSERT INTO lyricsCache (cacheKey, source, payloadJson)
                SELECT filePath, ?, '' FROM track WHERE id = ?
                """, arguments: [source, id])
            }
        }
        let facts = try await tracks.songFacts(profileId: profile, trackIds: [found, searched, never, 9999])
        #expect(facts[found]?.hasLyrics == true)
        #expect(facts[searched]?.hasLyrics == false)
        #expect(facts[never]?.hasLyrics == false)
        #expect(facts[9999] == nil)
    }

    @Test("facts are read for more songs than one statement can name")
    func manyFacts() async throws {
        var ids: [Int64] = []
        for index in 0 ..< 1100 {
            try ids.append(add("Song \(index)"))
        }
        let facts = try await tracks.songFacts(profileId: profile, trackIds: ids)
        #expect(facts.count == 1100)
    }

    @Test("a heading sorts its natural way first, then turns round")
    func headings() {
        #expect(SongOrder.title.clicking(.title) == SongOrder(.title, .descending))
        #expect(SongOrder.title.clicking(.artist) == SongOrder(.artist))
        #expect(SongOrder.title.clicking(.plays) == SongOrder(.plays, .descending))
        #expect(SongOrder(.plays, .descending).clicking(.plays) == SongOrder(.plays))
    }
}
