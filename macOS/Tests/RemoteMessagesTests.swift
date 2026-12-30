import Foundation
@testable import MacAMP
import Persistence
import Services
import Testing

@Suite("Phone remote: what the Mac and the phone say")
struct RemoteMessagesTests {
    private func command(_ json: String) throws -> RemoteCommand {
        try RemoteJSON.decoder.decode(RemoteCommand.self, from: Data(json.utf8))
    }

    @Test("every key of the phone is understood")
    func commands() throws {
        for (word, wanted) in [
            ("play", RemoteCommand.play), ("pause", .pause), ("toggle", .toggle), ("next", .next),
            ("previous", .previous), ("mute", .mute),
        ] {
            #expect(try command(#"{"do":"\#(word)"}"#) == wanted)
        }
        #expect(try command(#"{"do":"seek","to":12.5}"#) == .seek(12.5))
        #expect(try command(#"{"do":"volume","to":40}"#) == .volume(40))
        #expect(try command(#"{"do":"shuffle","on":true}"#) == .shuffle(true))
        #expect(try command(#"{"do":"repeat","to":"one"}"#) == .repeats(.one))
        #expect(try command(#"{"do":"playPlaylist","playlist":3}"#) == .playPlaylist(3, place: nil, shuffled: false))
        #expect(try command(#"{"do":"playPlaylist","playlist":3,"place":2,"shuffled":true}"#)
            == .playPlaylist(3, place: 2, shuffled: true))
        #expect(try command(#"{"do":"playFound","song":7,"search":"moon"}"#) == .playFound(song: 7, search: "moon"))
        #expect(try command(#"{"do":"playNext","song":7}"#) == .playNext(7))
        #expect(try command(#"{"do":"enqueue","song":7}"#) == .enqueue(7))
        #expect(try command(#"{"do":"add","song":7,"playlist":3}"#) == .add(song: 7, playlist: 3))
        #expect(try command(#"{"do":"favourite","song":7,"on":false}"#) == .favourite(7, false))
        #expect(try command(#"{"do":"preset","name":"Rock"}"#) == .preset("Rock"))
        #expect(try command(#"{"do":"band","band":4,"to":-3.5}"#) == .band(4, -3.5))
        #expect(try command(#"{"do":"key","playlist":3,"on":true}"#) == .key(playlist: 3, true))
        let key = UUID()
        #expect(try command(#"{"do":"jump","key":"\#(key.uuidString)"}"#) == .jump(key))
    }

    @Test("what isn't on the phone can't be asked for either", arguments: [
        #"{"do":"deletePlaylist","playlist":3}"#, #"{"do":"remove","song":3,"playlist":3}"#, #"{"do":"rename"}"#,
        #"{"do":"seek"}"#, #"{"do":"volume","to":"loud"}"#, #"{"do":"repeat","to":"twice"}"#, "{}", "[]", "",
    ])
    func refused(_ json: String) {
        #expect(throws: (any Error).self) { try command(json) }
    }

    private func state(elapsed: Double, isPlaying: Bool = true, volume: Int = 50) -> RemoteState {
        RemoteState(
            look: .neon, song: nil, isPlaying: isPlaying, elapsed: elapsed, duration: 200, volume: volume,
            shuffle: false, repeats: "off", playlist: nil,
            equalizer: .init(preset: "Flat", presets: ["Flat"], gains: [0]), queueVersion: 1, listsVersion: 0
        )
    }

    @Test("a song that only played on is no news, a jump in it and everything else is")
    func news() {
        #expect(!state(elapsed: 15).isNews(comparedTo: state(elapsed: 10), after: 5))
        #expect(!state(elapsed: 15.9).isNews(comparedTo: state(elapsed: 10), after: 5))
        #expect(state(elapsed: 40).isNews(comparedTo: state(elapsed: 10), after: 5))
        #expect(state(elapsed: 0).isNews(comparedTo: state(elapsed: 10), after: 5))
        #expect(state(elapsed: 15, volume: 51).isNews(comparedTo: state(elapsed: 10), after: 5))
        #expect(!state(elapsed: 10, isPlaying: false).isNews(
            comparedTo: state(elapsed: 10, isPlaying: false),
            after: 90
        ))
        #expect(state(elapsed: 10, isPlaying: false).isNews(comparedTo: state(elapsed: 10), after: 0))
    }

    @Test("a page that stayed open through an update is told of it")
    func update() throws {
        let sent = try JSONSerialization.jsonObject(with: RemoteJSON.encoder.encode(state(elapsed: 0)))
        #expect((sent as? [String: Any])?["version"] as? String == RemotePage.version)
        #expect(!RemotePage.version.hasPrefix("0"))
        var newer = state(elapsed: 0)
        newer.version = "next"
        #expect(newer.isNews(comparedTo: state(elapsed: 0), after: 0))
    }

    @Test("numbers that are none are sent as nothing")
    func soundNumbers() {
        #expect(RemoteDeck.sound(.nan) == 0)
        #expect(RemoteDeck.sound(.infinity) == 0)
        #expect(RemoteDeck.sound(-3) == 0)
        #expect(RemoteDeck.sound(12.5) == 12.5)
    }

    @Test("where a file is on the disk is never said")
    func noPaths() throws {
        let record = TrackRecord(
            id: 4,
            filePath: "/Users/someone/Music/secret folder/song.flac",
            title: "Song",
            duration: 9
        )
        for song in [RemoteSong(record), RemoteSong(TrackRef(record: record))] {
            let sent = try RemoteJSON.encoder.encode(song).words
            #expect(sent.contains("Song"))
            #expect(!sent.contains("secret") && !sent.contains("/"))
        }
    }

    @Test("a wave is made as long as the phone wants it")
    func wave() {
        #expect(RemoteDeck.reduce([0, 1, 0, 1], to: 2) == [50, 50])
        #expect(RemoteDeck.reduce([0.5], to: 3) == [50, 50, 50])
        #expect(RemoteDeck.reduce([2, -1], to: 2) == [100, 0])
        #expect(RemoteDeck.reduce([], to: 5) == [])
        #expect(RemoteDeck.reduce((0 ..< 1000).map { Float($0) / 999 }, to: 72).count == 72)
    }
}
