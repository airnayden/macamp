// ArtistDetailView — one artist: the albums side by side, and every song below them.
import DesignSystem
import Persistence
import Services
import SwiftUI

struct ArtistDetailView: View {
    let artist: ArtistRecord

    @Environment(AppEnvironment.self) private var environment
    @State private var albums: ArtistAlbumsModel?
    @State private var tracks: [TrackRecord]?

    var body: some View {
        Group {
            if let tracks, let albums, let id = artist.id, !tracks.isEmpty || !albums.albums.isEmpty {
                SongList(tracks: tracks, source: .artistDetail(id: id)) {
                    ArtistHead(artist: artist, tracks: tracks, albums: albums) { shuffled in
                        environment.playAll(tracks, shuffled: shuffled, source: .artistDetail(id: id))
                    }
                }
            } else if tracks == nil {
                Waiting()
            } else {
                NothingHere(
                    icon: "music.mic",
                    title: MacAMPStrings.artistEmptyTitle,
                    message: MacAMPStrings.artistEmptyMessage
                )
            }
        }
        .onStage()
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: environment.libraryRevision) { await load() }
    }

    private func load() async {
        guard let id = artist.id else { return tracks = [] }
        let model = ArtistAlbumsModel(
            repository: AlbumRepository(environment.database),
            artistId: id,
            profileId: environment.activeProfileId
        )
        await model.loadInitial()
        albums = model
        let repository = TrackRepository(environment.database)
        tracks = await Task.detached {
            var found: [TrackRecord] = []
            var cursor: PageCursor<String>?
            repeat {
                guard let page = try? repository.tracksByArtist(artistId: id, after: cursor, limit: 200) else { break }
                found += page.items
                cursor = page.nextCursor
            } while cursor != nil && found.count < 5000
            return found
        }.value
    }
}

private struct ArtistHead: View {
    let artist: ArtistRecord
    let tracks: [TrackRecord]
    let albums: ArtistAlbumsModel
    let onPlay: (_ shuffled: Bool) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: artist.shownName)
                .headingWords(30)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, ScreenLayout.edge)
                .accessibilityAddTraits(.isHeader)
            if !albums.albums.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(albums.albums, id: \.id) { album in
                            NavigationLink(value: album) {
                                AlbumTile(album: album, detail: album.year.map(String.init), side: 132)
                            }
                            .buttonStyle(.plain)
                            .onAppear { albums.loadMoreIfLast(album) }
                        }
                    }
                    .padding(.horizontal, ScreenLayout.edge)
                    .padding(.vertical, 14)
                }
            }
            if !tracks.isEmpty {
                ListSummary(
                    text: SongCountStrings.short(
                        count: tracks.count,
                        seconds: tracks.reduce(0) { $0 + ($1.duration ?? 0) }
                    ),
                    onPlay: { onPlay(false) },
                    onShuffle: { onPlay(true) }
                )
            }
        }
        .padding(.bottom, 4)
    }
}
