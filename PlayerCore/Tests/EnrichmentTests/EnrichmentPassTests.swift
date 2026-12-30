// EnrichmentPassTests — what a looked-up song is linked to, and which songs a pass is for.
import Foundation
import Lyrics
import Metadata
import Persistence
import PlayerCoreTestSupport
@testable import Services
import Testing

@MainActor
@Suite("EnrichmentPassTests")
struct EnrichmentPassTests {
    private let database: AppDatabase
    private let writer = FakeMetadataWriter()
    private let defaults: UserDefaults

    private static let found = MetadataLookupResult(
        title: "Come Together", artist: "The Beatles", album: "Abbey Road", year: 1969
    )

    init() throws {
        database = try AppDatabase.makeEmpty()
        defaults = try #require(UserDefaults(suiteName: "EnrichmentPassTests.\(UUID().uuidString)"))
    }

    private func makeService() -> EnrichmentService {
        EnrichmentService(
            database: database,
            metadataFetcher: StubMetadataFetcher(returning: Self.found),
            metadataWriter: writer,
            lyricsProvider: FakeLyricsProvider()
        )
    }

    private func addSong(title: String? = nil, added: Double = 0) throws -> Int64 {
        let url = try makeTempAudioFile(ext: "mp3")
        let song = TrackRecord(
            filePath: url.path, title: title, artistName: "The Beatles", availability: .present, dateAdded: added
        )
        return try #require(try insertTrack(database, song).id)
    }

    @Test("a song whose album was looked up is on that album, and two share it")
    func linksTheAlbum() async throws {
        let ids = try [addSong(title: "Come Together"), addSong(title: "Something")]
        let service = makeService()

        service.start()
        await service.finished()

        let songs = try ids.map { try #require(try fetchTrack(database, id: $0)) }
        let albumId = try #require(songs[0].albumId)
        #expect(songs[1].albumId == albumId)
        #expect(songs[0].artistId != nil)
        let album = try await database.writer.read { try AlbumRecord.fetchOne($0, key: albumId) }
        #expect(album?.title == "Abbey Road")
        #expect(album?.artistId == songs[0].artistId)
        #expect(service.changedSongs == 2)
    }

    @Test("what the listener changed meanwhile is not written over")
    func leavesOtherChangesAlone() async throws {
        let id = try addSong(title: "Come Together")
        let before = try #require(try fetchTrack(database, id: id))
        try await database.writer.write { try $0.execute(sql: "UPDATE track SET genre = 'Rock'") }
        var filled = before
        filled.albumTitle = "Abbey Road"

        await makeService().commit(filled, over: before)

        let after = try #require(try fetchTrack(database, id: id))
        #expect(after.albumTitle == "Abbey Road")
        #expect(after.genre == "Rock")
    }

    @Test("a pass for new songs leaves the old ones and all files alone")
    func newSongsOnly() async throws {
        let old = try addSong(added: 100)
        let new = try addSong(added: 200)
        let service = makeService()

        service.start(.newSongs(after: 100))
        await service.finished()

        #expect(service.progress.total == 1)
        #expect(try fetchTrack(database, id: old)?.albumTitle == nil)
        #expect(try fetchTrack(database, id: new)?.albumTitle == "Abbey Road")
        #expect(writer.calls.isEmpty)
    }

    // MARK: As they come in

    private func makeLookup(_ service: EnrichmentService, isOn: Bool = true) -> NewSongLookup {
        NewSongLookup(
            service: service,
            database: database,
            defaults: defaults,
            pause: .milliseconds(5),
            isOn: { isOn },
            isImporting: { false }
        )
    }

    @Test("songs added after the first look are looked up, those before it are not")
    func looksUpWhatComesIn() async throws {
        let old = try addSong(added: Date().timeIntervalSince1970 - 60)
        let service = makeService()
        let lookup = makeLookup(service)
        lookup.start()
        defer { lookup.stop() }

        let new = try addSong(added: Date().timeIntervalSince1970 + 1)
        await pollUntil { service.changedSongs == 1 && !service.isRunning }

        #expect(try fetchTrack(database, id: new)?.albumTitle == "Abbey Road")
        #expect(try fetchTrack(database, id: old)?.albumTitle == nil)
    }

    @Test("a song that came in before MacAMP was quit is looked up the next time")
    func goesOnNextTime() async throws {
        defaults.set(100.0, forKey: NewSongLookup.key)
        let song = try addSong(added: 200)
        let service = makeService()
        let lookup = makeLookup(service)
        lookup.start()
        defer { lookup.stop() }

        await pollUntil { defaults.double(forKey: NewSongLookup.key) == 200 }

        #expect(try fetchTrack(database, id: song)?.albumTitle == "Abbey Road")
        #expect(defaults.double(forKey: NewSongLookup.key) == 200)
    }

    @Test("switched off, nothing is asked, and switching it on does not bring it back")
    func switchedOff() async throws {
        defaults.set(100.0, forKey: NewSongLookup.key)
        let song = try addSong(added: 200)
        let service = makeService()
        let lookup = makeLookup(service, isOn: false)
        lookup.start()
        defer { lookup.stop() }

        await pollUntil { defaults.double(forKey: NewSongLookup.key) == 200 }

        #expect(defaults.double(forKey: NewSongLookup.key) == 200)
        #expect(service.progress.total == 0)
        #expect(try fetchTrack(database, id: song)?.albumTitle == nil)
    }
}
