// MusicBrainzResponses — what MusicBrainz answers, as far as MacAMP makes use of it.
//
// This file MUST NOT import AppKit or UIKit (PlayerCore portability invariant).
import Foundation

struct MBSearchResponse: Decodable {
    let recordings: [MBRecording]?
}

struct MBRecording: Decodable {
    let id: String?
    let title: String?
    let artistCredit: [MBArtistCredit]?
    let releases: [MBRelease]?
    let tags: [MBTag]?
    let genres: [MBTag]?
    /// Recording length in MILLISECONDS — the field duration matching is decided on.
    let length: Int?
    /// How well it fits the search, `0...100`.
    let score: Int?
    /// When it first came out, on whatever release that was.
    let firstReleaseDate: String?

    enum CodingKeys: String, CodingKey {
        case id, title, releases, tags, genres
        case length, score
        case firstReleaseDate = "first-release-date"
        case artistCredit = "artist-credit"
    }

    /// The full credited-artist string, joining each credit with its joinphrase
    /// (e.g. `"A feat. B"`), or `nil` when there is no credit.
    var creditedArtist: String? {
        guard let artistCredit, !artistCredit.isEmpty else { return nil }
        let joined = artistCredit
            .map { ($0.name ?? "") + ($0.joinphrase ?? "") }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : joined
    }

    /// The release a listener would name as the one the song is from: its album rather than
    /// one of the compilations it was put on later, which MusicBrainz lists in no order, and
    /// the album itself rather than its anniversary edition.
    var bestRelease: MBRelease? {
        releases?.min { ($0.standing, $0.date ?? "9999") < ($1.standing, $1.date ?? "9999") }
    }

    var standing: Int {
        bestRelease?.standing ?? MBRelease.noStanding
    }

    /// The highest-weighted name from curated `genres`, falling back to folksonomy
    /// `tags`, title-cased; `nil` when neither is present.
    var primaryGenre: String? {
        let pool = (genres?.isEmpty == false ? genres : tags) ?? []
        let best = pool.max { ($0.count ?? 0) < ($1.count ?? 0) }
        guard let name = best?.name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return nil }
        return name.capitalized(with: Locale(identifier: "en_US"))
    }
}

struct MBArtistCredit: Decodable {
    let name: String?
    let joinphrase: String?
}

struct MBRelease: Decodable {
    let id: String?
    let title: String?
    let date: String?
    let media: [MBMedium]?
    let status: String?
    let releaseGroup: MBReleaseGroup?

    static let noStanding = 20

    /// How proper a release it is, less being better: a studio album, an EP, a single, then
    /// compilations, live albums and the like; and any bootleg or promo after all of them.
    var standing: Int {
        let official = status == nil || status == "Official" ? 0 : 10
        guard releaseGroup?.secondaryTypes?.isEmpty ?? true else { return official + 3 }
        return switch releaseGroup?.primaryType {
        case nil, "Album": official
        case "EP": official + 1
        case "Single": official + 2
        default: official + 4
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, title, date, media, status
        case releaseGroup = "release-group"
    }

    /// Release year from the release `date`, falling back to the release group's
    /// first-release date.
    var releaseYear: Int? {
        MusicBrainzClient.year(from: date) ?? MusicBrainzClient.year(from: releaseGroup?.firstReleaseDate)
    }

    /// The first medium's first track number (`"number"` parsed, else `position`).
    var firstTrackNumber: Int? {
        guard let track = media?.first?.track?.first else { return nil }
        if let number = track.number, let parsed = Int(number) { return parsed }
        return track.position
    }

    /// The first medium's 1-based position (its disc number).
    var firstDiscNumber: Int? {
        media?.first?.position
    }

    /// The Cover Art Archive front-image URL for this release MBID, if any.
    var coverArtURL: URL? {
        guard let id, !id.isEmpty else { return nil }
        return URL(string: "https://coverartarchive.org/release/\(id)/front")
    }
}

struct MBReleaseGroup: Decodable {
    let firstReleaseDate: String?
    /// `"Album"`, `"EP"`, `"Single"`, …
    let primaryType: String?
    /// `"Compilation"`, `"Live"`, `"Soundtrack"`, …; none for a studio album.
    let secondaryTypes: [String]?

    enum CodingKeys: String, CodingKey {
        case firstReleaseDate = "first-release-date"
        case primaryType = "primary-type"
        case secondaryTypes = "secondary-types"
    }
}

struct MBMedium: Decodable {
    let position: Int?
    let track: [MBTrackEntry]?
}

struct MBTrackEntry: Decodable {
    let number: String?
    let position: Int?
}

struct MBTag: Decodable {
    let count: Int?
    let name: String?
}

// MARK: - MusicBrainz work-relationship JSON (composer lookup)

struct MBRecordingDetail: Decodable {
    let relations: [MBRelation]?

    var composerName: String? {
        relations?
            .lazy
            .filter { $0.targetType == "work" }
            .compactMap { $0.work?.composerName }
            .first
    }
}

struct MBRelation: Decodable {
    let type: String?
    let targetType: String?
    let artist: MBRelationArtist?
    let work: MBWork?

    enum CodingKeys: String, CodingKey {
        case type, artist, work
        case targetType = "target-type"
    }
}

struct MBWork: Decodable {
    let relations: [MBRelation]?

    var composerName: String? {
        relations?
            .lazy
            .filter { $0.type == "composer" && $0.targetType == "artist" }
            .compactMap { $0.artist?.name?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }
}

struct MBRelationArtist: Decodable {
    let name: String?
}
