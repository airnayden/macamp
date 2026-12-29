import Foundation
@testable import Lyrics
import Persistence
import Testing

/// Looking for a song by a line of its lyrics.
@Suite("LyricsLineSearchTests")
struct LyricsLineSearchTests {
    private let database: AppDatabase

    init() throws {
        database = try AppDatabase.makeEmpty()
    }

    @Test("the first line that says it is found, with the time it is sung")
    func findsTheLine() async throws {
        try add(
            "Lights",
            sings: [(2, "Every door is numbered"), (8.5, "Southbound lights, carry me over"), (20, "Lights!")]
        )
        try add("Other", sings: [(1, "Nothing of the kind")])
        let hit = try #require(try await search("lights carry").first)
        #expect(hit.track.title == "Lights")
        #expect(hit.line == "Southbound lights, carry me over")
        #expect(hit.time == 8.5)
        #expect(try await search("lights carry").count == 1)
    }

    @Test("lyrics without times are found too")
    func untimedLines() async throws {
        try add("Plain", sings: [(nil, "Somebody else's towels")])
        let hit = try #require(try await search("somebody").first)
        #expect(hit.time == nil)
    }

    @Test("songs come by title and stop at the limit; hidden and missing songs stay out")
    func orderLimitAndVisibility() async throws {
        try add("Bravo", sings: [(1, "carry me")])
        try add("Alpha", sings: [(1, "carry me")])
        try add("Charlie", sings: [(1, "carry me")])
        try add("Gone", sings: [(1, "carry me")], availability: .missing)
        try add("Superseded", sings: [(1, "carry me")]) { $0.cueSuppressed = true }
        #expect(try await search("carry").map(\.track.title) == ["Alpha", "Bravo", "Charlie"])
        #expect(try await search("carry", limit: 2).map(\.track.title) == ["Alpha", "Bravo"])
    }

    @Test("a song cut out of an album file stays out: its lines are timed from the start of that file")
    func cueSongs() async throws {
        try add("Cut", sings: [(1, "carry me")]) { $0.cueStartFrame = 4410 }
        #expect(try await search("carry").isEmpty)
    }

    @Test("another profile's folders are not searched")
    func profileScope() async throws {
        try add("Mine", sings: [(1, "carry me")])
        let other = try #require(ProfileRepository(database).create(ProfileRecord(name: "Other")).id)
        try LibraryRootRepository(database).addRoot(profileId: 1, path: "/music")
        #expect(try await search("carry").count == 1)
        #expect(try await search("carry", profileId: other).isEmpty)
    }

    @Test("case, accents, apostrophes and punctuation do not count", arguments: [
        ("CAFE", "Café on the corner"), ("щурците", "Щурците пеят"), ("dont stop", "Don’t stop, now"),
        ("don't", "I dont know"), ("youre", "You're the one"), ("me over", "carry me, over"), ("so", "Some say"),
    ])
    func matches(_ text: String, _ line: String) async throws {
        try add("Song", sings: [(1, line)])
        #expect(try await search(text).map(\.line) == [line])
    }

    @Test("words have to stand together and in order, and only the last may be cut short", arguments: [
        ("me carry", "carry me over"), ("car me", "carry me over"), ("so", "Also ran"), ("o", "Over"), ("", "Over"),
    ])
    func doesNotMatch(_ text: String, _ line: String) async throws {
        try add("Song", sings: [(1, line)])
        #expect(try await search(text).isEmpty)
    }

    // MARK: - Helpers

    private func search(_ text: String, profileId: Int64 = 1, limit: Int = 10) async throws -> [LyricsHit] {
        try await LyricsBrowseRepository(database).songs(singing: text, profileId: profileId, limit: limit)
    }

    private func add(
        _ title: String,
        sings lines: [(TimeInterval?, String)],
        availability: Availability = .present,
        change: (inout TrackRecord) -> Void = { _ in }
    ) throws {
        let path = "/music/\(title).mp3"
        var record = TrackRecord(
            filePath: path,
            title: title,
            sortTitle: title.lowercased(),
            availability: availability
        )
        change(&record)
        try TrackRepository(database).insert(record)
        try GRDBLyricsCache(database).store(
            Lyrics(lines: lines.map { LyricLine(time: $0.0, text: $0.1) }, source: .lrcFile),
            forKey: path
        )
    }
}
