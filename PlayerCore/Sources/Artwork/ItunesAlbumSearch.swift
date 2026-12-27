import Foundation

/// The iTunes Search API: the query for an album, and picking that album out of the
/// answer.
///
/// The API ranks by popularity and always answers with something — "Air Greatest Hits"
/// leads with Bob Seger's. A wrong cover is worse than none, so a result counts only
/// when both its title and its artist match.
enum ItunesAlbumSearch {
    struct Album: Decodable {
        var artistName: String?
        var collectionName: String?
        var artworkUrl100: String?
    }

    private struct Response: Decodable {
        var results: [Album]
    }

    static func url(for key: ArtworkRequest.AlbumKey) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: "\(key.artist) \(key.album)"),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "album"),
            URLQueryItem(name: "limit", value: "10"),
        ]
        return components?.url
    }

    /// The 600 px cover of `key`'s album in a search response, or `nil` when the album
    /// is not among the results. Throws when `response` is not a search response.
    static func coverURL(in response: Data, for key: ArtworkRequest.AlbumKey) throws -> URL? {
        let artists = artistNames(key.artist)
        let candidates = try JSONDecoder().decode(Response.self, from: response).results.filter {
            !artists.isDisjoint(with: artistNames($0.artistName ?? ""))
        }
        // The same edition first: "Discovery (Deluxe)" has a cover of its own.
        let match = candidates.first { folded($0.collectionName ?? "") == folded(key.album) }
            ?? candidates.first { folded(baseTitle($0.collectionName ?? "")) == folded(baseTitle(key.album)) }
        guard let thumbnail = match?.artworkUrl100, thumbnail.hasPrefix("https://") else { return nil }
        return URL(string: thumbnail.replacingOccurrences(of: "100x100bb", with: "600x600bb"))
    }

    /// `title` without what stores append to it: "(Remastered)", "[Deluxe]", " - EP".
    private static func baseTitle(_ title: String) -> String {
        let base = title
            .replacing(#/\s*[(\[][^)\]]*[)\]]/#, with: "")
            .replacing(#/\s+-\s+(?:EP|Single)$/#.ignoresCase(), with: "")
        return folded(base).isEmpty ? title : base
    }

    /// The whole credit plus each artist in it, so "Daft Punk" matches "Daft Punk feat.
    /// Pharrell Williams" while "Air" does not match "Air Supply".
    private static func artistNames(_ credit: String) -> Set<String> {
        let separator = #/\s*[,;/&+]\s*|\s+(?:and|feat\.?|ft\.?|featuring|with|vs\.?|x)\s+/#.ignoresCase()
        let names = [credit] + credit.split(separator: separator).map(String.init)
        return Set(names.map { folded($0.replacing(#/^\s*the\s+/#.ignoresCase(), with: "")) }).subtracting([""])
    }

    /// Letters and digits only, without case or accents and in Latin script, since the
    /// store lists "Кино" as "Kino". A name made of nothing else, such as "÷", stays as
    /// it is.
    private static func folded(_ name: String) -> String {
        let spelledOut = name.replacing("&", with: " and ")
        let plain = (spelledOut.applyingTransform(.toLatin, reverse: false) ?? spelledOut)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            )
        let kept = plain.filter { $0.isLetter || $0.isNumber }
        return kept.isEmpty ? plain.trimmingCharacters(in: .whitespacesAndNewlines) : kept
    }
}
