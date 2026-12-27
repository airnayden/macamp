// ArtworkService — the production ``ArtworkProviding`` that resolves cover art.
//
// Resolution order (each step falls through to the next on a miss):
//   1. EMBEDDED — art carried in the media file, read via the Metadata module's
//      ``MetadataReading``. Always tried first; needs no network. When the
//      requested file carries none, the request's alternates (the rest of the
//      album) are consulted in order.
//   2. FOLDER IMAGE — `cover.jpg`, `folder.jpg`, … beside those files, via
//      ``FolderArtwork``. Needs no network either.
//   3. ONLINE — ``OnlineCoverFinder``, and only when the request allows the network
//      AND the service was given a finder. Neither is the default, so the default
//      path is hermetic.
//
// The chosen bytes are downsampled to the requested rendition and content-hashed.
// Foundation + Metadata only — no AppKit/UIKit.
import Foundation
import Metadata

/// Resolves cover art from the listener's own files, then, when allowed, from the
/// internet. The production ``ArtworkProviding``.
public struct ArtworkService: ArtworkProviding {
    private let metadataReader: any MetadataReading
    private let onlineCovers: OnlineCoverFinder?

    public init(metadataReader: any MetadataReading, onlineCovers: OnlineCoverFinder? = nil) {
        self.metadataReader = metadataReader
        self.onlineCovers = onlineCovers
    }

    public func artwork(for request: ArtworkRequest) async throws -> ArtworkResult {
        if let embedded = embeddedArtwork(for: request) {
            return finalize(data: embedded, source: .embedded, request: request)
        }
        if let folderImage = FolderArtwork.imageData(beside: request.localURLs) {
            return finalize(data: folderImage, source: .folderImage, request: request)
        }
        guard request.allowsNetwork, let onlineCovers else { throw ArtworkError.notFound }
        guard let cover = await onlineCovers.cover(
            for: completeAlbumKey(for: request),
            releaseMBID: request.releaseMBID
        ) else { throw ArtworkError.notFound }
        return finalize(data: cover.data, source: cover.source, request: request)
    }

    // MARK: Sources

    private func embeddedArtwork(for request: ArtworkRequest) -> Data? {
        for url in request.localURLs {
            if let data = embeddedArtwork(in: url) { return data }
        }
        return nil
    }

    private func embeddedArtwork(in url: URL) -> Data? {
        guard let metadata = try? metadataReader.readMetadata(from: url) else { return nil }
        let pictures = metadata.artwork
        guard !pictures.isEmpty else { return nil }
        let chosen = pictures.first { $0.type == .frontCover } ?? pictures[0]
        return chosen.data.isEmpty ? nil : chosen.data
    }

    /// The request's album, with whatever the caller did not know read from the file's
    /// tags: the player has a track's artist but not its album.
    private func completeAlbumKey(for request: ArtworkRequest) -> ArtworkRequest.AlbumKey {
        var key = request.albumKey
        guard key.artist.isEmpty || key.album.isEmpty,
              let url = request.sourceURL,
              let tags = try? metadataReader.readMetadata(from: url)
        else { return key }
        if key.artist.isEmpty { key.artist = tags.artist ?? "" }
        if key.album.isEmpty { key.album = tags.album ?? "" }
        return key
    }

    // MARK: Finalize

    private func finalize(
        data: Data,
        source: ArtworkSource,
        request: ArtworkRequest
    ) -> ArtworkResult {
        let processed = rendered(data, for: request.rendition)
        return ArtworkResult(
            data: processed,
            contentHash: ArtworkImageProcessing.contentHash(of: processed),
            source: source,
            pixelWidth: ArtworkImageProcessing.pixelSize(of: processed)?.width,
            pixelHeight: ArtworkImageProcessing.pixelSize(of: processed)?.height
        )
    }

    private func rendered(_ data: Data, for rendition: ArtworkRendition) -> Data {
        switch rendition {
        case let .thumbnail(maxPixel):
            (try? ArtworkImageProcessing.downsample(data, maxPixel: maxPixel)) ?? data
        case .full:
            data
        }
    }
}

private extension ArtworkRequest {
    /// Every local file that may carry the artwork, best candidate first.
    var localURLs: [URL] {
        (sourceURL.map { [$0] } ?? []) + alternateSourceURLs
    }
}
