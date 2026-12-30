import Artwork
import CoreGraphics
import Foundation
import Persistence

/// Cover art for the album and artist screens — one resolver, so a grid tile and the
/// detail page it opens never disagree about whether there is a cover.
///
/// `online` is the Settings switch for looking a missing cover up on the internet.
extension AppEnvironment {
    func artwork(for album: AlbumRecord, maxPixel: CGFloat, online: Bool) async -> CGImage? {
        guard let albumId = album.id else { return nil }
        let tracks = try? await TrackRepository(database).artworkCandidates(albumId: albumId)
        return await artwork(from: tracks ?? [], albumTitle: album.title, maxPixel: Int(maxPixel), online: online)
    }

    /// An artist has no picture of their own: this is the cover of one of their albums.
    func artwork(for artist: ArtistRecord, maxPixel: CGFloat, online: Bool) async -> CGImage? {
        guard let artistId = artist.id else { return nil }
        let tracks = try? await TrackRepository(database).artworkCandidates(artistId: artistId)
        return await artwork(
            from: tracks ?? [],
            albumTitle: tracks?.first?.albumTitle,
            maxPixel: Int(maxPixel),
            online: online
        )
    }

    /// The small cover of a song in a list, from memory where possible.
    ///
    /// Songs of one album share the album's cover, found the same way the album's own
    /// screen finds it. A song without an album has only its own file to look in.
    ///
    /// - Parameters:
    ///   - revision: the library's. After it changes, songs that had no cover are asked again.
    ///   - store: where covers of this size are kept; `nil` for the ones of the lists.
    func songCover(
        for track: TrackRecord,
        maxPixel: Int,
        revision: Int,
        online: Bool,
        in store: SongCoverStore? = nil
    ) async -> CGImage? {
        await (store ?? songCovers).cover(for: SongCoverStore.Key(track), revision: revision) { [self] in
            var sources = [track]
            if let albumId = track.albumId {
                let album = try? await TrackRepository(database).artworkCandidates(albumId: albumId)
                if let album, !album.isEmpty { sources = album }
            }
            return await artwork(
                from: sources,
                albumTitle: track.albumTitle,
                maxPixel: maxPixel,
                online: online && track.albumId != nil
            )
        }
    }

    private func artwork(
        from tracks: [TrackRecord],
        albumTitle: String?,
        maxPixel: Int,
        online: Bool
    ) async -> CGImage? {
        guard let first = tracks.first else { return nil }
        let request = ArtworkRequest(
            albumKey: ArtworkRequest.AlbumKey(artist: first.artistName ?? "", album: albumTitle ?? ""),
            sourceURL: URL(fileURLWithPath: first.filePath),
            alternateSourceURLs: tracks.dropFirst().map { URL(fileURLWithPath: $0.filePath) },
            rendition: .thumbnail(maxPixel: maxPixel),
            allowsNetwork: online
        )
        let result = try? await artworkProvider.artwork(for: request)
        return await AlbumArtImage.decodeOffMain(result?.data, maxPixel: maxPixel)
    }
}
