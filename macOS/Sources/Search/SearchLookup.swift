// SearchLookup — reads the artists, albums, playlists and lyrics that match, off the main
// thread and at the same time.
import Foundation
import Lyrics
import Persistence

struct SearchLookup {
    let database: AppDatabase
    let profileId: Int64
    let playlists: [PlaylistRecord]

    /// Enough of each kind to find one that begins with the words among those that only
    /// contain them.
    private static let candidates = 24

    func answers(for text: String) async -> SearchAnswers {
        async let artists = artists(text)
        async let albums = albums(text)
        async let lines = try? LyricsBrowseRepository(database)
            .songs(singing: text, profileId: profileId, limit: SearchGroups.lines)
        return await SearchAnswers(
            artists: artists,
            albums: albums,
            playlists: SearchGroups.bestFirst(matching(text), for: text) { $0.name },
            lines: lines ?? []
        )
    }

    private func artists(_ text: String) async -> [ArtistRecord] {
        let page = await Task.detached { [database, profileId] in
            try? ArtistRepository(database)
                .artistsWithAlbumCounts(profileId: profileId, nameFilter: text, limit: Self.candidates)
        }.value
        return SearchGroups.bestFirst(page?.items.map(\.artist) ?? [], for: text) { $0.name }
    }

    private func albums(_ text: String) async -> [(album: AlbumRecord, artist: String?)] {
        let page = await Task.detached { [database, profileId] in
            try? AlbumRepository(database)
                .albumsWithTrackCounts(profileId: profileId, titleFilter: text, limit: Self.candidates)
        }.value
        let found = page?.items.map { (album: $0.album, artist: $0.artistName) } ?? []
        return SearchGroups.bestFirst(found, for: text) { $0.album.title }
    }

    private func matching(_ text: String) -> [PlaylistRecord] {
        let needle = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return playlists.filter { $0.name.localizedStandardContains(needle) }
    }
}
