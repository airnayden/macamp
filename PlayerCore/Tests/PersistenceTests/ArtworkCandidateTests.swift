import Foundation
import Persistence
import Testing

/// Which files the album and artist screens open to find a cover.
@Suite("ArtworkCandidateTests")
struct ArtworkCandidateTests {
    private let database: AppDatabase
    private let artistId: Int64
    private let firstAlbum: Int64
    private let secondAlbum: Int64

    init() throws {
        database = try AppDatabase.makeEmpty()
        let artist = try ArtistRepository(database).insert(ArtistRecord(name: "Artist", sortName: "artist"))
        artistId = try #require(artist.id)
        let albums = AlbumRepository(database)
        firstAlbum = try #require(albums.insert(AlbumRecord(title: "A", sortTitle: "a", artistId: artistId)).id)
        secondAlbum = try #require(albums.insert(AlbumRecord(title: "B", sortTitle: "b", artistId: artistId)).id)
    }

    @Test("an album offers its reachable files in playing order")
    func albumSkipsUnreachableFiles() async throws {
        try add("a3", album: firstAlbum, number: 3)
        try add("a1", album: firstAlbum, number: 1, availability: .missing)
        try add("a2", album: firstAlbum, number: 2)
        try add("a4", album: firstAlbum, number: 4, availability: .externalOffline)
        try add("b1", album: secondAlbum, number: 1)

        let candidates = try await TrackRepository(database).artworkCandidates(albumId: firstAlbum)

        #expect(candidates.map(\.filePath) == ["/a2", "/a3"])
    }

    @Test("an artist offers one file per album before a second from any")
    func artistAlternatesBetweenAlbums() async throws {
        try add("a1", album: firstAlbum, number: 1)
        try add("a2", album: firstAlbum, number: 2)
        try add("b1", album: secondAlbum, number: 1)
        try add("b2", album: secondAlbum, number: 2)

        let candidates = try await TrackRepository(database).artworkCandidates(artistId: artistId, limit: 3)

        #expect(candidates.map(\.filePath) == ["/a1", "/b1", "/a2"])
    }

    @Test("segments of one cue image count as one file")
    func cueSegmentsCollapse() async throws {
        try add("image", album: firstAlbum, number: 1, cueStartFrame: 0)
        try add("image", album: firstAlbum, number: 2, cueStartFrame: 1000)

        let candidates = try await TrackRepository(database).artworkCandidates(albumId: firstAlbum)

        #expect(candidates.map(\.filePath) == ["/image"])
    }

    private func add(
        _ name: String,
        album: Int64,
        number: Int,
        availability: Availability = .present,
        cueStartFrame: Int64 = TrackRecord.wholeFileCueStartFrame
    ) throws {
        var record = TrackRecord(filePath: "/\(name)", title: name, sortTitle: name, availability: availability)
        record.albumId = album
        record.artistId = artistId
        record.trackNumber = number
        record.cueStartFrame = cueStartFrame
        try TrackRepository(database).insert(record)
    }
}
