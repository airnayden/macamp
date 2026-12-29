import Foundation
import GRDB
import Persistence
import Testing

/// The order the Albums and Artists grids page in. Read one row at a time, so every row
/// is also a page boundary: a cursor that disagrees with the sort skips or repeats one.
@Suite("BrowseOrderTests")
struct BrowseOrderTests {
    private static let albums: [(title: String?, year: Int?)] = [
        ("Zebra", 1999), ("abba", 2004), ("ABBA", 1975), ("\u{C9}toile", 2004), ("Eagle", nil),
        ("Abba", 2004), ("Яворов", 1999), ("боен", 2004), (nil, 1975), ("1999", 1999), ("Fool", 20_040_131),
    ]

    private let database: AppDatabase

    init() throws {
        database = try AppDatabase.makeEmpty()
        for (index, album) in Self.albums.enumerated() {
            let artist = try ArtistRepository(database)
                .insert(ArtistRecord(name: album.title, sortName: album.title ?? ""))
            let record = try AlbumRepository(database).insert(
                AlbumRecord(title: album.title, sortTitle: album.title, artistId: artist.id, year: album.year)
            )
            var track = TrackRecord(filePath: "/\(index).mp3", availability: .present)
            track.artistId = artist.id
            track.albumId = record.id
            // Pairs of albums that came in within the same second.
            track.dateAdded = 1_700_000_000 + Double(index / 2 * 60)
            try TrackRepository(database).insert(track)
        }
    }

    @Test("titles read A–Z whatever their case, accents and script")
    func titleOrder() throws {
        let titles = try pagedAlbums(.title(.ascending)).map { $0.title ?? "" }
        let expected = ["", "1999", "abba", "ABBA", "abba", "Eagle", "\u{C9}toile", "Fool", "Zebra", "боен", "Яворов"]
        #expect(titles.map { $0.lowercased() } == expected.map { $0.lowercased() })
        #expect(try pagedAlbums(.title(.descending)).map(\.id) == pagedAlbums(.title(.ascending)).map(\.id).reversed())
    }

    @Test("years go either way, with each year's albums A–Z both times")
    func yearOrder() throws {
        let years: [[String]] = [
            ["eagle"], ["", "abba"], ["1999", "zebra", "яворов"],
            ["abba", "abba", "\u{E9}toile", "боен"], ["fool"],
        ]
        let oldestFirst = try pagedAlbums(.year(.ascending)).map { ($0.title ?? "").lowercased() }
        let newestFirst = try pagedAlbums(.year(.descending)).map { ($0.title ?? "").lowercased() }
        #expect(oldestFirst == years.flatMap(\.self))
        #expect(newestFirst == years.reversed().flatMap(\.self))
    }

    @Test("the newest arrivals come first, albums of the same second A–Z")
    func addedOrder() throws {
        let newestFirst = try pagedAlbums(.added(.descending)).map { ($0.title ?? "").lowercased() }
        #expect(newestFirst == [
            "fool", "", "1999", "боен", "яворов", "abba", "eagle", "abba", "\u{E9}toile", "abba", "zebra",
        ])
        #expect(try pagedAlbums(.added(.ascending)).map { ($0.title ?? "").lowercased() }.first == "abba")
    }

    @Test("a song added later brings its album back to the top")
    func newSongBringsTheAlbumUp() throws {
        let repository = AlbumRepository(database)
        let zebra = try #require(try pagedAlbums(.added(.descending)).last)
        var track = TrackRecord(filePath: "/late.mp3", availability: .present)
        track.albumId = zebra.id
        track.dateAdded = 1_800_000_000
        try TrackRepository(database).insert(track)
        let first = try #require(try repository.albumsWithTrackCounts(
            profileId: 1, order: .added(.descending), limit: 1
        ).items.first)
        #expect(first.album.id == zebra.id)
        #expect(first.addedAt == 1_800_000_000)
        #expect(first.trackCount == 2)
        #expect(first.artistName == "Zebra")
    }

    @Test("artists follow the same rules")
    func artistOrder() throws {
        let repository = ArtistRepository(database)
        for direction in SortDirection.allCases {
            let paged = try paged { try repository.artistsWithAlbumCounts(
                profileId: 1, direction: direction, after: $0, limit: 1
            ) }
            let names = paged.map { ($0.artist.name ?? "").lowercased() }
            #expect(try names == pagedAlbums(.title(direction)).map { ($0.title ?? "").lowercased() })
        }
    }

    @Test("a filter keeps the order")
    func filteredOrder() throws {
        let repository = AlbumRepository(database)
        let paged = try paged { try repository.albumsWithTrackCounts(
            profileId: 1, titleFilter: "abba", order: .year(.descending), after: $0, limit: 1
        ) }
        #expect(paged.map(\.album.year) == [2004, 2004, 1975])
    }

    private func pagedAlbums(_ order: AlbumBrowseOrder) throws -> [AlbumRecord] {
        let repository = AlbumRepository(database)
        return try paged { try repository.albumsWithTrackCounts(profileId: 1, order: order, after: $0, limit: 1) }
            .map(\.album)
    }

    private func paged<Item>(
        _ fetch: (PageCursor<String>?) throws -> Page<Item, String>
    ) throws -> [Item] {
        var items: [Item] = []
        var cursor: PageCursor<String>?
        repeat {
            let page = try fetch(cursor)
            items += page.items
            cursor = page.nextCursor
        } while cursor != nil && items.count <= Self.albums.count
        return items
    }
}
