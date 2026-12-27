@testable import Artwork
import Foundation
import Metadata
import Testing

/// Covers from the internet: only the right album's, and never more lookups than needed.
@Suite("OnlineCoverFinderTests")
struct OnlineCoverFinderTests {
    private typealias Key = ArtworkRequest.AlbumKey

    private static let discovery = Key(artist: "Daft Punk", album: "Discovery")

    // MARK: - Matching

    @Test("a result counts only when artist and title both match", arguments: [
        ("Daft Punk", "Discovery", "Daft Punk", "Discovery", true),
        ("daft punk", "DISCOVERY", "Daft Punk", "Discovery (Remastered)", true),
        ("Daft Punk feat. Romanthony", "Discovery", "Daft Punk", "Discovery", true),
        ("The Beatles", "Help!", "Beatles", "Help", true),
        ("Simon and Garfunkel", "Bookends", "Simon & Garfunkel", "Bookends", true),
        ("Beyonce", "Halo", "Beyonc\u{E9}", "Halo - Single", true),
        ("Щурците", "20 Години", "ЩУРЦИТЕ", "20 години", true),
        ("Ed Sheeran", "\u{F7}", "Ed Sheeran", "\u{F7} (Deluxe)", true),
        ("Кино", "Группа крови", "Kino", "Группа крови", true),
        ("Air", "Greatest Hits", "Air Supply", "Greatest Hits", false),
        ("Air", "Greatest Hits", "Bob Seger & The Silver Bullet Band", "Greatest Hits", false),
        ("Daft Punk", "Discovery", "Daft Punk", "Homework", false),
        ("Daft Punk", "Discovery", "Vitamin String Quartet", "Discovery", false),
    ])
    func matching(artist: String, album: String, foundArtist: String, foundAlbum: String, matches: Bool) throws {
        let response = try searchResponse([(foundArtist, foundAlbum, "1")])
        let url = try ItunesAlbumSearch.coverURL(in: response, for: Key(artist: artist, album: album))
        #expect(url?.absoluteString == (matches ? "https://art.example.com/1/600x600bb.jpg" : nil))
    }

    @Test("the same edition wins over a more popular one")
    func sameEditionFirst() throws {
        let response = try searchResponse([
            ("Someone Else", "Discovery", "wrong"),
            ("Daft Punk", "Discovery", "plain"),
            ("Daft Punk", "Discovery (Deluxe)", "deluxe"),
        ])
        let deluxe = Key(artist: "Daft Punk", album: "Discovery (Deluxe)")
        #expect(try ItunesAlbumSearch.coverURL(in: response, for: deluxe)?.pathComponents[1] == "deluxe")
        #expect(try ItunesAlbumSearch.coverURL(in: response, for: Self.discovery)?.pathComponents[1] == "plain")
    }

    // MARK: - Lookups

    @Test("a found cover is kept, across launches")
    func foundCoverIsKept() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = try ArtworkImageProcessingTests.fixtureData()
        let network = try store(answering: [("Daft Punk", "Discovery", "1")])
        let finder = try OnlineCoverFinder(network: network, cache: ArtworkCache(directory: folder, maxByteSize: 0))
        #expect(await finder.cover(for: Self.discovery, releaseMBID: nil)?.data == image)
        #expect(await finder.cover(for: Self.discovery, releaseMBID: nil)?.source == .cache)
        #expect(await network.requestedURLs.count == 2, "one search, one image")

        let offline = RecordingNetworkFetcher { _ in (Data(), 0) }
        let relaunched = try OnlineCoverFinder(
            network: offline,
            cache: ArtworkCache(directory: folder, maxByteSize: 0)
        )
        #expect(await relaunched.cover(for: Self.discovery, releaseMBID: nil)?.data == image)
        #expect(await offline.requestedURLs.isEmpty)
    }

    @Test("an album without a cover is asked about once")
    func missIsRemembered() async throws {
        let network = try store(answering: [("Someone Else", "Discovery", "1")])
        let finder = OnlineCoverFinder(network: network)
        for _ in 0 ..< 3 {
            #expect(await finder.cover(for: Self.discovery, releaseMBID: nil) == nil)
        }
        #expect(await network.requestedURLs.count == 1)
    }

    @Test("tiles asking for the same album at once share one lookup")
    func simultaneousRequestsShareALookup() async throws {
        let network = try store(answering: [("Daft Punk", "Discovery", "1")])
        let finder = OnlineCoverFinder(network: network)
        let found = await withTaskGroup(of: Bool.self) { group in
            for _ in 0 ..< 10 {
                group.addTask { await finder.cover(for: Self.discovery, releaseMBID: nil) != nil }
            }
            return await group.reduce(into: 0) { $0 += $1 ? 1 : 0 }
        }
        #expect(found == 10)
        #expect(await network.requestedURLs.count == 2)
    }

    @Test("a refusal stops every lookup, then they resume", arguments: [403, 429, 503])
    func refusalPausesLookups(status: Int) async {
        let network = RecordingNetworkFetcher { _ in (Data(), status) }
        let finder = OnlineCoverFinder(network: network, retryDelay: .milliseconds(200))
        _ = await finder.cover(for: Self.discovery, releaseMBID: nil)
        _ = await finder.cover(for: Self.discovery, releaseMBID: nil)
        _ = await finder.cover(for: Key(artist: "Air", album: "Moon Safari"), releaseMBID: nil)
        #expect(await network.requestedURLs.count == 1)

        try? await Task.sleep(for: .milliseconds(250))
        _ = await finder.cover(for: Self.discovery, releaseMBID: nil)
        #expect(await network.requestedURLs.count == 2, "a refusal is not remembered as a miss")
    }

    @Test("a sign-in page answering for iTunes is not taken as a miss")
    func captivePortalIsNotAMiss() async {
        let network = RecordingNetworkFetcher { _ in (Data("<html>Sign in</html>".utf8), 200) }
        let finder = OnlineCoverFinder(network: network, retryDelay: .zero)
        _ = await finder.cover(for: Self.discovery, releaseMBID: nil)
        _ = await finder.cover(for: Self.discovery, releaseMBID: nil)
        #expect(await network.requestedURLs.count == 2)
    }

    @Test("a lookup past the limit waits, and is never sent once no longer wanted")
    func lookupsPastTheLimitWait() async throws {
        let network = try store(answering: [])
        let finder = OnlineCoverFinder(network: network, lookupLimit: 2, lookupWindow: .seconds(3600))
        for number in 1 ... 2 {
            _ = await finder.cover(for: Key(artist: "Artist", album: "\(number)"), releaseMBID: nil)
        }
        let scrolledAway = Task { await finder.cover(for: Key(artist: "Artist", album: "3"), releaseMBID: nil) }
        try await Task.sleep(for: .milliseconds(100))
        scrolledAway.cancel()
        #expect(await scrolledAway.value == nil)
        #expect(await network.requestedURLs.count == 2)
    }

    @Test("a waiting lookup goes out once the window has moved on")
    func waitingLookupIsSentLater() async throws {
        let network = try store(answering: [("Daft Punk", "Discovery", "1")])
        let window = Duration.milliseconds(300)
        let finder = OnlineCoverFinder(network: network, lookupLimit: 1, lookupWindow: window)
        let start = ContinuousClock.now
        _ = await finder.cover(for: Key(artist: "Artist", album: "1"), releaseMBID: nil)
        #expect(await finder.cover(for: Self.discovery, releaseMBID: nil) != nil)
        #expect(start.duration(to: .now) >= window)
    }

    @Test("without both names there is nothing to look up")
    func incompleteKeyIsNotSearched() async throws {
        let network = try store(answering: [("Daft Punk", "Discovery", "1")])
        let finder = OnlineCoverFinder(network: network)
        #expect(await finder.cover(for: Key(artist: "Daft Punk", album: ""), releaseMBID: nil) == nil)
        #expect(await finder.cover(for: Key(artist: "", album: "Discovery"), releaseMBID: nil) == nil)
        #expect(await network.requestedURLs.isEmpty)
    }

    @Test("the album the player does not know comes from the file's tags")
    func albumFromTags() async throws {
        let network = try store(answering: [("Daft Punk", "Discovery", "1")])
        let service = ArtworkService(
            metadataReader: FakeMetadataReader(metadata: TrackMetadata(artist: "Daft Punk", album: "Discovery")),
            onlineCovers: OnlineCoverFinder(network: network)
        )
        let result = try await service.artwork(for: ArtworkRequest(
            albumKey: Key(artist: "Daft Punk", album: ""),
            sourceURL: URL(fileURLWithPath: "/nowhere/1.flac"),
            allowsNetwork: true
        ))
        #expect(result.source == .itunes)
    }

    // MARK: - Fixtures

    // swiftlint:disable:next large_tuple
    private typealias Listing = (artist: String, title: String, id: String)

    /// iTunes answering every search with `albums`, and every image URL with a real image.
    private func store(answering albums: [Listing]) throws -> RecordingNetworkFetcher {
        let response = try searchResponse(albums)
        let image = try ArtworkImageProcessingTests.fixtureData()
        return RecordingNetworkFetcher { url in
            (url.host == "itunes.apple.com" ? response : image, 200)
        }
    }

    private func searchResponse(_ albums: [Listing]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["results": albums.map {
            [
                "artistName": $0.artist,
                "collectionName": $0.title,
                "artworkUrl100": "https://art.example.com/\($0.id)/100x100bb.jpg",
            ]
        }])
    }
}
