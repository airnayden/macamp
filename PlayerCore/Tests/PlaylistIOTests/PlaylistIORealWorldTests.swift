import Foundation
import GRDB
import Persistence
import Testing

/// Playlists as other players actually write them, not as MacAMP exports them:
/// `file://` URIs (VLC, Strawberry, Rhythmbox), classic-Mac CR line endings
/// (Music.app), Windows `\` separators (foobar2000, Winamp), and filenames whose
/// Unicode normalization differs from the one the library scanner stored.
@Suite("PlaylistIO real-world files")
struct PlaylistIORealWorldTests {
    private let basePath = "/Music"

    @Test("m3u8 entries written as percent-encoded file:// URIs resolve")
    func m3uFileURIs() throws {
        let playlistIO = try seededIO()
        let contents = """
        #EXTM3U
        #EXTINF:210,Artist One - Song One
        file:///Music/song-one.flac
        #EXTINF:185,Spaced Out
        file:///Music/My%20Song.flac
        #EXTVLCOPT:network-caching=1000
        file://localhost/Music/sub/song-two.flac
        """
        let result = try playlistIO.importPlaylist(contents: contents, format: .m3u8, basePath: basePath)

        #expect(result.unresolved.isEmpty)
        #expect(result.tracks.map(\.filePath) == [
            "/Music/song-one.flac", "/Music/My Song.flac", "/Music/sub/song-two.flac",
        ])
    }

    @Test("pls entries written as file:// URIs resolve")
    func plsFileURIs() throws {
        let playlistIO = try seededIO()
        let contents = """
        [playlist]
        File1=file:///Music/song-one.flac
        Title1=Song One
        File2=file:///Music/My%20Song.flac
        NumberOfEntries=2
        Version=2
        """
        let result = try playlistIO.importPlaylist(contents: contents, format: .pls, basePath: basePath)

        #expect(result.unresolved.isEmpty)
        #expect(result.tracks.map(\.filePath) == ["/Music/song-one.flac", "/Music/My Song.flac"])
    }

    @Test("classic-Mac CR-only line endings split into lines", arguments: [PlaylistFormat.m3u, .pls])
    func carriageReturnLineEndings(format: PlaylistFormat) throws {
        let playlistIO = try seededIO()
        let lines = format == .pls
            ? ["[playlist]", "File1=song-one.flac", "File2=/Music/sub/song-two.flac", "File3=ghost.flac"]
            : ["#EXTM3U", "#EXTINF:210,Song One", "song-one.flac", "/Music/sub/song-two.flac", "ghost.flac"]
        let result = try playlistIO.importPlaylist(
            contents: lines.joined(separator: "\r") + "\r",
            format: format,
            basePath: basePath
        )

        #expect(result.tracks.map(\.filePath) == ["/Music/song-one.flac", "/Music/sub/song-two.flac"])
        let ghost = try #require(result.unresolved.first)
        #expect(result.unresolved.count == 1)
        #expect(ghost.lineNumber == (format == .pls ? 4 : 5))
    }

    @Test("Windows backslash-separated relative paths resolve")
    func windowsSeparators() throws {
        let playlistIO = try seededIO()
        let contents = "#EXTM3U\r\nsub\\song-two.flac\r\n.\\song-one.flac\r\n"
        let result = try playlistIO.importPlaylist(contents: contents, format: .m3u, basePath: basePath)

        #expect(result.unresolved.isEmpty)
        #expect(result.tracks.map(\.filePath) == ["/Music/sub/song-two.flac", "/Music/song-one.flac"])
    }

    @Test("a playlist's Unicode normalization need not match the library's")
    func unicodeNormalization() throws {
        let decomposed = "/Music/Beyonce\u{301} - Cafe\u{301}.flac"
        let precomposed = "/Music/Beyonc\u{E9} - Caf\u{E9}.flac"
        let appDB = try AppDatabase.makeEmpty()
        try appDB.writer.write { db in
            _ = try PlaylistIOFixtures.insertNamedTrack(db, path: decomposed, title: "NFD", artist: nil)
            _ = try PlaylistIOFixtures.insertNamedTrack(
                db, path: "/Music/Bj\u{F6}rk.flac", title: "NFC", artist: nil
            )
        }
        let playlistIO = PlaylistFileIO(appDB)
        let contents = "#EXTM3U\n\(precomposed)\n/Music/Bjo\u{308}rk.flac\n"
        let result = try playlistIO.importPlaylist(contents: contents, format: .m3u8, basePath: basePath)

        #expect(result.unresolved.isEmpty)
        #expect(result.tracks.compactMap(\.title) == ["NFD", "NFC"])
    }

    @Test("an unresolved file:// entry reports the decoded path it looked for")
    func unresolvedFileURIReportsDecodedPath() throws {
        let playlistIO = try seededIO()
        let result = try playlistIO.importPlaylist(
            contents: "#EXTM3U\nfile:///Music/Not%20Here.flac\n",
            format: .m3u,
            basePath: basePath
        )

        let missing = try #require(result.unresolved.first)
        #expect(missing.rawPath == "file:///Music/Not%20Here.flac")
        #expect(missing.resolvedPath == "/Music/Not Here.flac")
        #expect(missing.lineNumber == 2)
    }

    @Test("a file reached through a symlink resolves; an unscanned one reports its real path")
    func realPathFallbackAndOnDiskPath() throws {
        // The temporary directory lives under /var, a symlink to /private/var, so a
        // playlist spells these paths differently from the library's real paths.
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("macamp-realpath-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        for name in ["Scanned.flac", "Unscanned.flac"] {
            FileManager.default.createFile(atPath: directory.appendingPathComponent(name).path, contents: Data())
        }
        let realDirectory = try #require(realPath(directory.path))
        try #require(realDirectory != directory.path, "the temporary directory should be reached through a symlink")
        let appDB = try AppDatabase.makeEmpty()
        try appDB.writer.write { db in
            _ = try PlaylistIOFixtures.insertNamedTrack(
                db, path: realDirectory + "/Scanned.flac", title: "Scanned", artist: nil
            )
        }

        let result = try PlaylistFileIO(appDB).importPlaylist(
            contents: "#EXTM3U\nScanned.flac\nUnscanned.flac\nMissing.flac\n",
            format: .m3u,
            basePath: directory.path
        )

        #expect(result.tracks.compactMap(\.title) == ["Scanned"])
        #expect(result.unresolved.map(\.rawPath) == ["Unscanned.flac", "Missing.flac"])
        #expect(result.unresolved.map(\.onDiskPath) == [realDirectory + "/Unscanned.flac", nil])
    }

    private func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private func seededIO() throws -> PlaylistFileIO {
        let appDB = try AppDatabase.makeEmpty()
        try appDB.writer.write { db in
            for path in ["/Music/song-one.flac", "/Music/sub/song-two.flac", "/Music/My Song.flac"] {
                _ = try PlaylistIOFixtures.insertNamedTrack(db, path: path, title: nil, artist: nil)
            }
        }
        return PlaylistFileIO(appDB)
    }
}
