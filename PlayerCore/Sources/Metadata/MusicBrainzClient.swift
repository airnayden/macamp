// MusicBrainzClient — the production online metadata lookup over URLSession.
//
// Queries the MusicBrainz web service (https://musicbrainz.org/doc/MusicBrainz_API):
// `GET /ws/2/recording?query=artist:"…"+recording:"…"&fmt=json` and maps
// the best match to ``MetadataLookupResult``. No API key is required.
//
// MusicBrainz REQUIRES a descriptive User-Agent and rate-limits anonymous callers
// to ~1 request/second. This client always sends a User-Agent and serialises its
// requests so consecutive lookups are spaced at least ``minimumInterval`` apart
// (an internal ``RateLimiter`` actor). A 404 means "no match" (returns `nil`), not
// an error.
//
// IMPORTANT: this type is NEVER instantiated on a test/preview path — those inject
// ``MockMetadataFetcher`` so no live network request is made.
//
// This file MUST NOT import AppKit or UIKit (PlayerCore portability invariant).
import Foundation

/// Errors surfaced by ``MusicBrainzClient``.
public enum OnlineMetadataError: Error, Equatable {
    /// The configured base URL or query could not form a valid request URL.
    case invalidURL
    /// MusicBrainz returned a non-200, non-404 HTTP status.
    case httpStatus(Int)
}

/// The production ``OnlineMetadataFetching`` backed by `URLSession` + MusicBrainz.
public struct MusicBrainzClient: OnlineMetadataFetching {
    private let session: URLSession
    private let baseURLString: String
    private let userAgent: String
    private let limiter: MusicBrainzRateLimiter

    /// Creates a client.
    ///
    /// - Parameters:
    ///   - session: the `URLSession` to use (defaults to `.shared`).
    ///   - baseURLString: the MusicBrainz origin (defaults to the public server).
    ///   - userAgent: a descriptive User-Agent (MusicBrainz REQUIRES one).
    ///   - minimumInterval: minimum spacing between requests when no shared
    ///     `limiter` is injected (defaults to one second).
    ///   - limiter: an optional SHARED ``MusicBrainzRateLimiter``. Inject the same
    ///     instance here and into ``MusicBrainzInfoClient`` so both clients share a
    ///     single 1-req/sec gate to musicbrainz.org. When `nil`, a private limiter
    ///     is created from `minimumInterval`.
    public init(
        session: URLSession = .shared,
        baseURLString: String = "https://musicbrainz.org",
        userAgent: String = "MacAMP/1.0 (https://example.com)",
        minimumInterval: Duration = .seconds(1),
        limiter: MusicBrainzRateLimiter? = nil
    ) {
        self.session = session
        self.baseURLString = baseURLString
        self.userAgent = userAgent
        self.limiter = limiter ?? MusicBrainzRateLimiter(minimumInterval: minimumInterval)
    }

    public func lookup(
        artist: String?,
        title: String?,
        album: String?,
        duration: TimeInterval?
    ) async throws -> MetadataLookupResult? {
        guard let request = try makeRequest(artist: artist, title: title, album: album) else {
            return nil
        }
        await limiter.awaitSlot()
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OnlineMetadataError.httpStatus(-1)
        }
        if http.statusCode == 404 {
            return nil
        }
        guard http.statusCode == 200 else {
            throw OnlineMetadataError.httpStatus(http.statusCode)
        }
        return try Self.parseFirstMatch(from: data, duration: duration)
    }

    /// Builds the search request, or `nil` when there is nothing usable to search
    /// for (no artist AND no title) — so the caller short-circuits without a request.
    private func makeRequest(artist: String?, title: String?, album: String?) throws -> URLRequest? {
        var query = Self.luceneQuery(artist: artist, title: title, album: album)
        guard !query.isEmpty else { return nil }
        // Asks for nothing more, only puts songs from proper albums first.
        if Self.nonBlank(album) == nil { query += " status:official primarytype:album" }
        guard var components = URLComponents(string: baseURLString) else {
            throw OnlineMetadataError.invalidURL
        }
        components.path = "/ws/2/recording"
        // Many candidates, not one: MusicBrainz ranks on the words alone, so the top hit is
        // routinely a concert, a compilation or another edit. Still ONE request.
        components.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "fmt", value: "json"),
            URLQueryItem(name: "limit", value: "25"),
        ]
        guard let url = components.url else {
            throw OnlineMetadataError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    public func lookupComposer(recordingID: String) async throws -> String? {
        guard let request = try makeComposerRequest(recordingID: recordingID) else {
            return nil
        }
        await limiter.awaitSlot()
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OnlineMetadataError.httpStatus(-1)
        }
        if http.statusCode == 404 {
            return nil
        }
        guard http.statusCode == 200 else {
            throw OnlineMetadataError.httpStatus(http.statusCode)
        }
        return Self.parseComposer(from: data)
    }

    /// Builds the recording-lookup request whose `inc` pulls the linked work plus
    /// the work's own artist relationships in ONE call, or `nil` for a blank MBID.
    private func makeComposerRequest(recordingID: String) throws -> URLRequest? {
        let mbid = recordingID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !mbid.isEmpty else { return nil }
        guard var components = URLComponents(string: baseURLString) else {
            throw OnlineMetadataError.invalidURL
        }
        components.path = "/ws/2/recording/\(mbid)"
        components.queryItems = [
            URLQueryItem(name: "inc", value: "work-rels+work-level-rels+artist-rels"),
            URLQueryItem(name: "fmt", value: "json"),
        ]
        guard let url = components.url else {
            throw OnlineMetadataError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}

// MARK: - Query construction (internal test seam)

extension MusicBrainzClient {
    /// Composes the Lucene `query` value: `artist:"…" AND recording:"…" AND release:"…"`,
    /// phrase-quoting each present term and dropping the blank ones. Exposed
    /// `internal` so a `@testable` test can lock the query format; production calls
    /// it via ``makeRequest``.
    static func luceneQuery(artist: String?, title: String?, album: String?) -> String {
        var clauses: [String] = []
        if let artist = nonBlank(artist) { clauses.append("artist:\(quote(artist))") }
        if let title = nonBlank(title) { clauses.append("recording:\(quote(title))") }
        if let album = nonBlank(album) { clauses.append("release:\(quote(album))") }
        return clauses.joined(separator: " AND ")
    }

    private static func quote(_ term: String) -> String {
        let escaped = term.replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    private static func nonBlank(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

// MARK: - Response mapping (internal test seam)

extension MusicBrainzClient {
    /// The widest gap (seconds) between a candidate's length and the requested
    /// duration that still counts as the same recording — anything further apart is a
    /// different edit (radio cut, live take, extended mix). Mirrors the lyrics client.
    static let durationTolerance: TimeInterval = 15

    /// How many seconds a more proper release makes up for, see ``MBRelease/standing``. A song
    /// has far more concert recordings than studio ones, and one of those is always of just
    /// the right length by accident.
    static let secondsPerStanding = 4.0

    /// Picks the candidate most likely to *be* the requested recording.
    ///
    /// With a known `duration` the winner is nearest to it, among the candidates within
    /// ``durationTolerance``, with a handicap for the less proper releases. When nothing
    /// qualifies — no `duration`, no candidate carries a `length`, or every one is out of
    /// tolerance, as with the longer cut of a music video — it is the one on the most proper
    /// release among those that fit the search about as well as the first. Equals keep
    /// MusicBrainz's own ranking. A candidate that is on no release at all only counts when
    /// none is: it cannot say which album the song is from.
    static func bestMatch(from recordings: [MBRecording], duration: TimeInterval?) -> MBRecording? {
        let released = recordings.filter { $0.bestRelease != nil }
        let candidates = released.isEmpty ? recordings : released
        let nearby = candidates.compactMap { candidate -> (recording: MBRecording, distance: Double)? in
            guard let duration, let length = candidate.length else { return nil }
            let delta = abs(TimeInterval(length) / 1000 - duration)
            guard delta <= durationTolerance else { return nil }
            return (candidate, delta + Double(candidate.standing) * secondsPerStanding)
        }
        if let nearest = nearby.min(by: { $0.distance < $1.distance }) { return nearest.recording }
        let fitting = (candidates.first?.score ?? 0) - 5
        return candidates
            .filter { ($0.score ?? 0) >= fitting }
            .min { $0.standing < $1.standing }
    }

    /// Decodes a MusicBrainz `/ws/2/recording` search body and maps the best candidate
    /// — ``bestMatch(from:duration:)`` with a `duration`, else the first (search-ranked)
    /// recording — to a ``MetadataLookupResult``, or `nil` when the body has no
    /// recordings. Exposed `internal` for `@testable` tests; production calls it via
    /// ``lookup(artist:title:album:duration:)``.
    ///
    /// - Throws: a `DecodingError` for a malformed body (never for "no match").
    static func parseFirstMatch(from data: Data, duration: TimeInterval? = nil) throws -> MetadataLookupResult? {
        let response = try JSONDecoder().decode(MBSearchResponse.self, from: data)
        guard let recording = bestMatch(from: response.recordings ?? [], duration: duration) else { return nil }
        let release = recording.bestRelease
        let result = MetadataLookupResult(
            title: recording.title,
            artist: recording.creditedArtist,
            album: release?.title,
            albumArtist: nil,
            genre: recording.primaryGenre,
            year: year(from: recording.firstReleaseDate) ?? release?.releaseYear,
            trackNumber: release?.firstTrackNumber,
            discNumber: release?.firstDiscNumber,
            artworkURL: release?.coverArtURL,
            recordingID: recording.id
        )
        return result.isEmpty ? nil : result
    }

    /// Parses a leading 4-digit Gregorian year from a MusicBrainz date string
    /// (`"1969"`, `"1969-09-26"`), or `nil` when absent/too short.
    static func year(from dateString: String?) -> Int? {
        guard let dateString, dateString.count >= 4 else { return nil }
        return Int(dateString.prefix(4))
    }

    /// Extracts the first "composer" artist credited to any work linked to the
    /// recording in a `/ws/2/recording/{mbid}?inc=work-rels+work-level-rels+artist-rels`
    /// body. A malformed/relation-free body is "no composer" (`nil`), never an
    /// error — composer enrichment is strictly best-effort. Exposed `internal` for
    /// `@testable` tests; production calls it via ``lookupComposer(recordingID:)``.
    static func parseComposer(from data: Data) -> String? {
        guard let detail = try? JSONDecoder().decode(MBRecordingDetail.self, from: data) else {
            return nil
        }
        return detail.composerName
    }
}
