import Foundation
import GRDB
import Persistence
import Testing

/// The Albums and Artists filter fields, which ask the database rather than the tiles
/// already loaded.
@Suite("NameFilterTests")
struct NameFilterTests {
    private let database: AppDatabase

    init() throws {
        database = try AppDatabase.makeEmpty()
        let names = ["Abbey Road", "100% Hits", "Beyonc\u{E9}", "\u{417}\u{435}\u{43C}\u{44F}", "Roadhouse"]
        for name in names {
            let artist = try ArtistRepository(database).insert(ArtistRecord(name: name, sortName: name))
            let album = try AlbumRepository(database)
                .insert(AlbumRecord(title: name, sortTitle: name, artistId: artist.id))
            var track = TrackRecord(filePath: "/\(name).mp3", title: name, availability: .present)
            track.artistId = artist.id
            track.albumId = album.id
            try TrackRepository(database).insert(track)
        }
    }

    @Test("matches anywhere in the name, in any case and script", arguments: [
        ("road", ["Abbey Road", "Roadhouse"]),
        ("  ABBEY ", ["Abbey Road"]),
        ("\u{417}\u{415}\u{41C}", ["\u{417}\u{435}\u{43C}\u{44F}"]),
        ("beyonce\u{301}", ["Beyonc\u{E9}"]),
        ("nothing", []),
    ])
    func matching(text: String, expected: [String]) throws {
        #expect(try albumTitles(text) == expected)
        #expect(try artistNames(text) == expected)
    }

    @Test("LIKE wildcards are ordinary characters")
    func wildcardsAreLiteral() throws {
        #expect(try albumTitles("%") == ["100% Hits"])
        #expect(try albumTitles("_").isEmpty)
    }

    @Test("a blank filter keeps everything", arguments: [nil, "", "   "])
    func blankKeepsEverything(text: String?) throws {
        #expect(try albumTitles(text).count == 5)
        #expect(try artistNames(text).count == 5)
    }

    @Test("a filtered list pages like an unfiltered one")
    func filteredPaging() throws {
        let albums = AlbumRepository(database)
        let first = try albums.albumsWithTrackCounts(profileId: 1, titleFilter: "road", limit: 1)
        #expect(first.items.map(\.album.title) == ["Abbey Road"])
        #expect(first.items.first?.trackCount == 1)
        #expect(first.hasMore)

        let second = try albums.albumsWithTrackCounts(
            profileId: 1,
            titleFilter: "road",
            after: first.nextCursor,
            limit: 1
        )
        #expect(second.items.map(\.album.title) == ["Roadhouse"])
        #expect(!second.hasMore)
    }

    private func albumTitles(_ text: String?) throws -> [String] {
        try AlbumRepository(database).albumsWithTrackCounts(profileId: 1, titleFilter: text)
            .items.compactMap(\.album.title)
    }

    private func artistNames(_ text: String?) throws -> [String] {
        try ArtistRepository(database).artistsWithAlbumCounts(profileId: 1, nameFilter: text)
            .items.compactMap(\.artist.name)
    }
}
