@testable import Artwork
import Foundation
import Metadata
import Testing

/// Cover art that never leaves the disk: the rest of the album's tags, then a cover
/// image in the folder.
@Suite("LocalArtworkTests")
struct LocalArtworkTests {
    private static let album = ArtworkRequest.AlbumKey(artist: "Daft Punk", album: "Discovery")

    @Test("a track without art falls back to the rest of its album")
    func alternatesAreConsultedInOrder() async throws {
        let reader = PerFileMetadataReader(art: ["2.flac": Data([2]), "3.flac": Data([3])])
        let result = try await ArtworkService(metadataReader: reader).artwork(for: ArtworkRequest(
            albumKey: Self.album,
            sourceURL: URL(fileURLWithPath: "/nowhere/1.flac"),
            alternateSourceURLs: ["2.flac", "3.flac"].map { URL(fileURLWithPath: "/nowhere/\($0)") }
        ))

        #expect(result.source == .embedded)
        #expect(result.data == Data([2]))
        #expect(reader.filesRead == ["1.flac", "2.flac"], "stops at the first file carrying art")
    }

    @Test("a cover image in the folder is used when no file embeds one", arguments: [
        "cover.jpg", "Folder.JPG", "front.png", "AlbumArt.jpeg",
    ])
    func folderImage(name: String) async throws {
        try await withAlbumFolder { folder in
            let cover = try Self.coverImage()
            try cover.write(to: folder.appendingPathComponent(name))

            let result = try await Self.resolve(in: folder)

            #expect(result.source == .folderImage)
            #expect(result.data == cover)
        }
    }

    @Test("embedded art wins over a folder image")
    func embeddedWins() async throws {
        try await withAlbumFolder { folder in
            try Self.coverImage().write(to: folder.appendingPathComponent("cover.jpg"))

            let result = try await Self.resolve(in: folder, art: ["1.flac": Data([1])])

            #expect(result.source == .embedded)
        }
    }

    @Test("an unreadable cover is passed over for the next one")
    func undecodableCoverIsSkipped() async throws {
        try await withAlbumFolder { folder in
            let cover = try Self.coverImage()
            try Data("not an image".utf8).write(to: folder.appendingPathComponent("cover.jpg"))
            try cover.write(to: folder.appendingPathComponent("folder.png"))

            #expect(try await Self.resolve(in: folder).data == cover)
        }
    }

    @Test("other pictures in the folder are not mistaken for the cover")
    func unrelatedImagesAreIgnored() async throws {
        try await withAlbumFolder { folder in
            for name in ["booklet-01.jpg", "back.jpg", "cover.txt", "IMG_2041.png"] {
                try Self.coverImage().write(to: folder.appendingPathComponent(name))
            }

            await #expect(throws: ArtworkError.notFound) {
                _ = try await Self.resolve(in: folder)
            }
        }
    }

    // MARK: - Fixtures

    private static func resolve(in folder: URL, art: [String: Data] = [:]) async throws -> ArtworkResult {
        try await ArtworkService(metadataReader: PerFileMetadataReader(art: art)).artwork(for: ArtworkRequest(
            albumKey: album,
            sourceURL: folder.appendingPathComponent("1.flac")
        ))
    }

    private static func coverImage() throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/large-cover.png"))
    }

    private func withAlbumFolder(_ body: (URL) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("macamp-folder-art-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await body(folder)
    }
}

/// Serves embedded art per file name and records which files were opened.
private final class PerFileMetadataReader: MetadataReading, @unchecked Sendable {
    private let art: [String: Data]
    private let lock = NSLock()
    private var opened: [String] = []

    init(art: [String: Data]) {
        self.art = art
    }

    var filesRead: [String] {
        lock.withLock { opened }
    }

    func readMetadata(from url: URL) throws -> TrackMetadata {
        lock.withLock { opened.append(url.lastPathComponent) }
        let pictures = art[url.lastPathComponent].map {
            [EmbeddedArtwork(data: $0, mimeType: "image/jpeg", type: .frontCover)]
        }
        return TrackMetadata(artwork: pictures ?? [])
    }
}
