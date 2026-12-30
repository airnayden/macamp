// AlbumDetailView — one album: its cover, how long it plays, and its songs by number.
import DesignSystem
import Persistence
import Services
import SwiftUI

struct AlbumDetailView: View {
    let album: AlbumRecord

    @Environment(AppEnvironment.self) private var environment
    @State private var tracks: [TrackRecord]?

    var body: some View {
        Group {
            if let tracks, !tracks.isEmpty, let id = album.id {
                SongList(tracks: tracks, source: .albumDetail(id: id), leading: .number) {
                    AlbumHead(album: album, tracks: tracks) { shuffled in
                        environment.playAll(tracks, shuffled: shuffled, source: .albumDetail(id: id))
                    }
                }
            } else if tracks == nil {
                Waiting()
            } else {
                NothingHere(
                    icon: "music.note",
                    title: MacAMPStrings.albumEmptyTitle,
                    message: MacAMPStrings.albumEmptyMessage
                )
            }
        }
        .onStage()
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: environment.libraryRevision) { await load() }
    }

    private func load() async {
        guard let id = album.id else { return tracks = [] }
        let repository = TrackRepository(environment.database)
        tracks = await Task.detached {
            var found: [TrackRecord] = []
            var cursor: PageCursor<Int64>?
            repeat {
                guard let page = try? repository.tracksByAlbum(albumId: id, after: cursor, limit: 200) else { break }
                found += page.items
                cursor = page.nextCursor
            } while cursor != nil
            return found
        }.value
    }
}

private struct AlbumHead: View {
    let album: AlbumRecord
    let tracks: [TrackRecord]
    let onPlay: (_ shuffled: Bool) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                RecordCover(record: .album(album), side: 148)
                    .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: album.shownTitle)
                        .headingWords(24)
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: artist)
                        .words(16, .semibold)
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                        .lineLimit(2)
                    Text(verbatim: summary)
                        .words(14)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            PlayKeys(isStretched: true, onPlay: { onPlay(false) }, onShuffle: { onPlay(true) })
                .frame(maxWidth: 420)
        }
        .padding(.horizontal, ScreenLayout.edge)
        .padding(.bottom, 14)
    }

    private var artist: String {
        tracks.first?.artistName ?? String(localized: MacAMPStrings.unknownArtist)
    }

    private var summary: String {
        let songs = SongCountStrings.summary(
            count: tracks.count,
            seconds: tracks.reduce(0) { $0 + ($1.duration ?? 0) }
        )
        guard let year = album.year else { return songs }
        return "\(year), \(songs)"
    }
}
