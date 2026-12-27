// AlbumGridUITestFixture — more albums and artists than one grid page holds, with one
// recognisable pair sorting last.
//
// The Albums grid loads 80 at a time and the Artists grid 100, so whatever sorts last
// here is not loaded when either grid first appears: the case a filter that only looks
// at loaded tiles gets wrong.
import Foundation
import GRDB
import Persistence
import Services

#if DEBUG
    enum AlbumGridUITestFixture {
        /// Launch-environment switch. Absent ⇒ this file changes nothing. `1` seeds the
        /// albums before launch, `import` leaves them to a folder added by the test.
        static let environmentKey = "UITEST_SEED_ALBUM_GRID"
        static let fillerCount = 120
        static let lastAlbumTitle = "Zulu Nights"
        static let lastArtistName = "Zulu Quartet"

        static func seed(into database: AppDatabase, directory: URL) throws {
            try seedFillers(into: database, directory: directory)
            try seedLast(into: database, directory: directory)
        }

        fileprivate static func seedFillers(into database: AppDatabase, directory: URL) throws {
            try database.writer.write { db in
                for index in 1 ... fillerCount {
                    let number = String(format: "%03d", index)
                    try insert(db, album: "Album \(number)", artist: "Artist \(number)", directory: directory)
                }
            }
        }

        fileprivate static func seedLast(into database: AppDatabase, directory: URL) throws {
            try database.writer.write { db in
                try insert(db, album: lastAlbumTitle, artist: lastArtistName, directory: directory)
            }
        }

        private static func insert(_ db: Database, album: String, artist: String, directory: URL) throws {
            var artistRecord = ArtistRecord(name: artist, sortName: artist)
            try artistRecord.insert(db)
            var albumRecord = AlbumRecord(title: album, sortTitle: album, artistId: artistRecord.id)
            try albumRecord.insert(db)
            // A real file: the launch pass deletes tracks whose file is gone.
            let fileURL = directory.appendingPathComponent("\(album).mp3")
            FileManager.default.createFile(atPath: fileURL.path, contents: Data())
            var track = TrackRecord(
                filePath: fileURL.path,
                title: album,
                sortTitle: album.lowercased(),
                artistName: artist,
                duration: 123,
                availability: .present
            )
            track.artistId = artistRecord.id
            track.albumId = albumRecord.id
            track.albumTitle = album
            try track.insert(db)
        }

        // MARK: - Imported while the app runs

        private static var importDirectory: URL? {
            let environment = ProcessInfo.processInfo.environment
            guard environment[environmentKey] == "import" else { return nil }
            return environment["UITEST_SEED_PATH"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        }

        /// What "Add Folder…" picks: nothing, unless the test asked for an import.
        static func folderPicker() -> FakeFolderPicker {
            FakeFolderPicker(folders: importDirectory.map { [$0.appendingPathComponent("New Music")] } ?? [])
        }

        static func scanner(for database: AppDatabase) -> any LibraryScanning {
            importDirectory.map { ImportScanner(database: database, directory: $0) } ?? FakeLibraryScanner()
        }
    }

    /// Imports the album that sorts last, then waits for the test to create a file named
    /// `finish-import` before it imports the rest.
    private struct ImportScanner: LibraryScanning {
        let database: AppDatabase
        let directory: URL

        func events(for _: ScanRequest) -> AsyncStream<ScanEvent> {
            AsyncStream { continuation in
                let work = Task {
                    let total = AlbumGridUITestFixture.fillerCount + 1
                    try AlbumGridUITestFixture.seedLast(into: database, directory: directory)
                    continuation.yield(.progress(ScanProgress(processed: 1, total: total)))
                    let signal = directory.appendingPathComponent("finish-import").path
                    while !FileManager.default.fileExists(atPath: signal) {
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    try AlbumGridUITestFixture.seedFillers(into: database, directory: directory)
                    continuation.yield(.finished(ScanSummary(added: total)))
                    continuation.finish()
                }
                continuation.onTermination = { _ in work.cancel() }
            }
        }

        func scan(_ request: ScanRequest) async -> ScanSummary {
            for await case let .finished(summary) in events(for: request) {
                return summary
            }
            return ScanSummary()
        }
    }
#endif
