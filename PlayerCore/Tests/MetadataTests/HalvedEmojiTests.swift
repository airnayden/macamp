import Foundation
@testable import Metadata
import Testing

@Suite("Emoji another program cut in half")
struct HalvedEmojiTests {
    @Test("a halved emoji is made whole", arguments: [
        ("Echo Blues \u{F525}| Soulfire", "Echo Blues 🔥| Soulfire"),
        ("Moonlight Addiction \u{F319}\u{F50A} | Chill", "Moonlight Addiction 🌙🔊 | Chill"),
        ("моя лек \u{F923}\u{F602}(кой)\u{F602}\u{F923}", "моя лек 🤣😂(кой)😂🤣"),
        ("Laugh \u{F923}", "Laugh 🤣"),
        ("\u{F1E7}\u{F1EC}", "🇧🇬"),
    ])
    func mends(_ damaged: String, _ whole: String) {
        #expect(HalvedEmoji.mended(damaged) == whole)
        #expect(HalvedEmoji.isIn(damaged))
        #expect(!HalvedEmoji.isIn(whole))
        #expect(TrackMetadata(title: damaged).title == whole)
    }

    @Test("any other text stays as it is", arguments: [
        "Sultans Of Swing", "Пробвай, дофторе", "Hot 🔥 Tune ❤️", "藍", "歌 \u{F923}", "가수 \u{F92C}",
        "\u{F923}", "\u{F8FF} Music", "ＡＢＣ ﬁ", "",
    ])
    func leavesAlone(_ text: String) {
        #expect(HalvedEmoji.mended(text).unicodeScalars.elementsEqual(text.unicodeScalars))
        #expect(!HalvedEmoji.isIn(text))
    }

    @Test("whole emoji survive being written and read again", arguments: [
        TestFixtures.mp3, TestFixtures.flac, TestFixtures.m4a,
    ])
    func roundTrip(_ fixture: URL) throws {
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("emoji-\(UUID().uuidString).\(fixture.pathExtension)")
        try FileManager.default.copyItem(at: fixture, to: copy)
        defer { try? FileManager.default.removeItem(at: copy) }
        try SFBMetadataWriter(postsNotification: false).writeMetadata(WritableMetadata(title: "Hi 🔥 🤣"), to: copy)
        #expect(try SFBMetadataReader().readMetadata(from: copy).title == "Hi 🔥 🤣")
    }
}
