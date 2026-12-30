import Foundation
@testable import MacAMP
import Persistence
import Testing

@Suite("Phone remote: what its keys do on the Mac", .serialized)
@MainActor
struct RemoteDeckTests {
    private let fixture: RemoteFixture
    private var deck: RemoteDeck {
        fixture.deck
    }

    init() async throws {
        fixture = try await RemoteFixture()
    }

    @Test("a playlist plays from its beginning, or from a song in it")
    func playPlaylist() async {
        #expect(await deck.perform(.playPlaylist(fixture.first, place: nil, shuffled: false)))
        #expect(await RemoteFixture.wait { fixture.playing == "Alpha" })
        #expect(deck.state.playlist == fixture.first)
        #expect(deck.state.isPlaying)
        #expect(await deck.perform(.playPlaylist(fixture.first, place: 2, shuffled: false)))
        #expect(await RemoteFixture.wait { fixture.playing == "Gamma" })
    }

    @Test("what isn't there can't be played")
    func nothingToPlay() async {
        #expect(await !deck.perform(.playPlaylist(999, place: nil, shuffled: false)))
        #expect(await !deck.perform(.playPlaylist(fixture.second, place: nil, shuffled: false)))
        #expect(await !deck.perform(.playPlaylist(fixture.first, place: 3, shuffled: false)))
        #expect(await !deck.perform(.playPlaylist(fixture.first, place: -1, shuffled: false)))
        #expect(await !deck.perform(.playNext(999)))
        #expect(await !deck.perform(.seek(10)))
        #expect(await !deck.perform(.jump(UUID())))
        #expect(fixture.playing == nil)
    }

    @Test("pause, next and previous")
    func transport() async {
        _ = await deck.perform(.playPlaylist(fixture.first, place: nil, shuffled: false))
        #expect(await RemoteFixture.wait { deck.state.isPlaying })
        #expect(await deck.perform(.pause))
        #expect(await RemoteFixture.wait { !deck.state.isPlaying })
        #expect(await deck.perform(.play))
        #expect(await RemoteFixture.wait { deck.state.isPlaying })
        #expect(await deck.perform(.next))
        #expect(await RemoteFixture.wait { fixture.playing == "Beta" })
        #expect(await deck.perform(.previous))
        #expect(await RemoteFixture.wait { fixture.playing == "Alpha" })
    }

    @Test("volume, shuffle, repeat and the equalizer stay within what the Mac has")
    func settings() async {
        #expect(await deck.perform(.volume(140)))
        #expect(deck.state.volume == 100)
        #expect(await deck.perform(.volume(-5)))
        #expect(deck.state.volume == 0)
        #expect(await deck.perform(.shuffle(true)))
        #expect(deck.state.shuffle)
        #expect(await deck.perform(.repeats(.all)))
        #expect(deck.state.repeats == "all")
        #expect(await deck.perform(.band(4, 99)))
        #expect(deck.state.equalizer.gains[4] == 12)
        #expect(await !deck.perform(.band(10, 1)))
        #expect(await !deck.perform(.band(-1, 1)))
        #expect(await !deck.perform(.band(1, .nan)))
        #expect(await !deck.perform(.preset("No such preset")))
        #expect(await deck.perform(.preset("Flat")))
        #expect(deck.state.equalizer.preset == "Flat")
        #expect(deck.state.equalizer.gains.allSatisfy { $0 == 0 })
    }

    @Test("a song goes into a playlist once, and into none of somebody else's")
    func add() async throws {
        let song = fixture.songs[3]
        #expect(await deck.perform(.add(song: song, playlist: fixture.second)))
        #expect(await !deck.perform(.add(song: song, playlist: fixture.second)))
        #expect(try await fixture.titles(in: fixture.second) == ["Delta"])
        #expect(await !deck.perform(.add(song: 999, playlist: fixture.second)))

        let other = try #require(ProfileRepository(fixture.environment.database).create(ProfileRecord(name: "Other"))
            .id)
        let lists = PlaylistRepository(fixture.environment.database)
        let theirs = try #require(try await lists.create(named: "Theirs", profileId: other).id)
        #expect(await !deck.perform(.add(song: song, playlist: theirs)))
        #expect(try await fixture.titles(in: theirs).isEmpty)
        let shown = await deck.allPlaylists(keys: [], song: nil, in: RemoteLanguage(accepted: "en"))
        #expect(shown.map(\.name) == ["First", "Second"])
    }

    @Test("a playlist that fills itself by a rule takes no song")
    func smart() async throws {
        let lists = PlaylistRepository(fixture.environment.database)
        var record = PlaylistRecord(name: "By rule", profileId: ProfileRecord.guestID)
        record.isSmartPlaylist = true
        let rule = try #require(try await lists.insert(record).id)
        #expect(await !deck.perform(.add(song: fixture.songs[0], playlist: rule)))
        let shown = await deck.allPlaylists(keys: [rule], song: nil, in: RemoteLanguage(accepted: "en"))
        #expect(shown.first { $0.id == rule }?.takesSongs == false)
        #expect(shown.first { $0.id == rule }?.hasKey == true)
    }

    @Test("the queue shows what was put in by hand first, and a song of it can be played")
    func queue() async throws {
        _ = await deck.perform(.playPlaylist(fixture.first, place: nil, shuffled: false))
        #expect(await RemoteFixture.wait { fixture.playing == "Alpha" })
        #expect(await deck.perform(.playNext(fixture.songs[3])))
        let english = RemoteLanguage(accepted: "en")
        let queue = deck.queue(in: english)
        #expect(queue.queued.map(\.title) == ["Delta"])
        #expect(queue.following.map(\.title) == ["Beta", "Gamma"])
        #expect(queue.heading == "From “First”")
        let key = try #require(queue.following.last?.key)
        #expect(await deck.perform(.jump(key)))
        #expect(await RemoteFixture.wait { fixture.playing == "Gamma" })
    }

    @Test("a heart pressed on the phone is a heart on the Mac, and comes back to the phone")
    func favourite() async {
        _ = await deck.perform(.playPlaylist(fixture.first, place: nil, shuffled: false))
        #expect(await RemoteFixture.wait { fixture.playing == "Alpha" })
        deck.readFacts {}
        #expect(await RemoteFixture.wait { deck.state.song?.isFavourite == false })
        let news = RemoteNews(deck: deck)
        #expect(await deck.perform(.favourite(fixture.songs[0], true)))
        #expect(await RemoteFixture.wait { deck.state.song?.isFavourite == true })
        #expect(await deck.search("").map(\.title) == ["Alpha"])
        withExtendedLifetime(news) {}
    }

    @Test("a song a search found plays with the others it found behind it")
    func playFound() async {
        #expect(await deck.perform(.playFound(song: fixture.songs[1], search: "the")))
        #expect(await RemoteFixture.wait { fixture.playing == "Beta" })
        #expect(await !deck.perform(.playFound(song: fixture.songs[1], search: "gamma")))
    }

    @Test("a page that is open hears of a change by itself, and a phone that is removed hears no more")
    func news() async throws {
        let news = RemoteNews(deck: deck)
        let phone = UUID()
        var heard = news.listen(phone).makeAsyncIterator()
        #expect(news.phones == [phone])
        #expect(await heard.next() == Data("retry: 1500\n\n".utf8))
        let first = try #require(await heard.next())
        #expect(first.words.hasPrefix("event: state\ndata: {"))
        _ = await deck.perform(.volume(17))
        var last = ""
        while !last.contains(#""volume":17"#), let next = await heard.next() {
            last = next.words
        }
        #expect(last.contains(#""volume":17"#))
        news.dismiss(phone)
        while await heard.next() != nil {}
        #expect(await RemoteFixture.wait { news.phones.isEmpty })
    }
}
