// Songs an earlier version read with their emoji cut in half, see ``HalvedEmoji``.
import Foundation
import GRDB
import Metadata
import Persistence
@testable import Services
import Testing

struct HalvedEmojiRescanTests {
    @Test func rescanMendsHalvedEmojiAndNothingElse() async throws {
        let database = try AppDatabase.makeEmpty()
        let dir = try ScannerFixtures.makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try ScannerFixtures.writeFile(in: dir, name: "one.mp3")
        let tags = TrackMetadata(title: "\u{F923}\u{F602} (Live)", artist: "Camden Fire")
        let scanner = LibraryScanner(database: database, metadataReader: FakeMetadataReader(metadata: tags))
        _ = await scanner.scan(.directory(dir))
        // As an earlier version stored it, with an album name from a lookup since.
        try await database.writer.write { db in
            try db.execute(sql: """
            UPDATE track SET title = ?, sortTitle = 'x', albumTitle = 'Looked up', isFavourite = 1, playCount = 7
            """, arguments: ["藍\u{F602} (Live)"])
        }

        #expect(await scanner.scan(.directory(dir)) == ScanSummary(updated: 1))
        let row = try await database.writer.read { try TrackRecord.fetchOne($0) }
        let song = try #require(row)
        #expect(song.title == "🤣😂 (Live)")
        #expect(song.sortTitle == SortKey.sortKeyOrNil("🤣😂 (Live)"))
        #expect(song.artistName == "Camden Fire")
        #expect(song.albumTitle == "Looked up")
        #expect(song.isFavourite)
        #expect(song.playCount == 7)

        #expect(await scanner.scan(.directory(dir)) == ScanSummary(skipped: 1), "mended once, then left alone")
    }
}
