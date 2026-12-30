// EnrichmentService+Fill — which details of a song are missing, and filling them in without
// ever touching one that is there.
//
// This file MUST NOT import AppKit or UIKit (PlayerCore portability invariant).
import Foundation
import Metadata
import Persistence

extension EnrichmentService {
    static func needsMetadata(_ track: TrackRecord) -> Bool {
        isBlank(track.title) || isBlank(track.artistName) || isBlank(track.albumTitle)
            || isBlank(track.albumArtist) || isBlank(track.genre)
            || track.year == nil || track.trackNumber == nil
    }

    static func applyTextFields(
        from result: MetadataLookupResult,
        to record: inout TrackRecord,
        patch: inout WritableMetadata
    ) {
        if isBlank(record.title), let title = result.title {
            record.title = title
            record.sortTitle = SortKey.sortKeyOrNil(title)
            patch.title = title
        }
        if isBlank(record.artistName), let artist = result.artist {
            record.artistName = artist
            patch.artist = artist
        }
        if isBlank(record.albumTitle), let album = result.album {
            record.albumTitle = album
            patch.album = album
        }
        if isBlank(record.albumArtist), let albumArtist = result.albumArtist {
            record.albumArtist = albumArtist
            patch.albumArtist = albumArtist
        }
        if isBlank(record.genre), let genre = result.genre {
            record.genre = genre
            patch.genre = genre
        }
    }

    static func applyNumericFields(
        from result: MetadataLookupResult,
        to record: inout TrackRecord,
        patch: inout WritableMetadata
    ) {
        if record.year == nil, let year = result.year {
            record.year = year
            patch.year = year
        }
        if record.trackNumber == nil, let trackNumber = result.trackNumber {
            record.trackNumber = trackNumber
            patch.trackNumber = trackNumber
        }
        if record.discNumber == nil, let discNumber = result.discNumber {
            record.discNumber = discNumber
            patch.discNumber = discNumber
        }
    }

    /// Writable only when the format can carry tags AND the file is not read-only;
    /// .wav/.aiff and locked files fall out here so the file write is skipped.
    static func shouldWriteFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        guard SFBMetadataWriter.writableExtensions.contains(ext) else { return false }
        return FileManager.default.isWritableFile(atPath: url.path)
    }

    static func isBlank(_ value: String?) -> Bool {
        guard let value else { return true }
        return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
