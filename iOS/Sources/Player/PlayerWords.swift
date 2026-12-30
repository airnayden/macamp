// PlayerWords — the name of the song, who sings it, its album and its heart.
import DesignSystem
import Persistence
import SwiftUI

struct PlayerWords: View {
    /// Beside the lyrics, where no tape or amplifier shows what is playing.
    let showsCover: Bool
    let onOpenAlbum: (AlbumRecord) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var record: TrackRecord?

    var body: some View {
        HStack(spacing: 12) {
            if showsCover { PlayingCover(side: 50) }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: environment.player.currentTrack?.shownTitle ?? "")
                    .headingWords(24)
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("player.title")
                HStack(spacing: 0) {
                    if let artist = environment.player.currentTrack?.artist, !artist.isEmpty {
                        Text(verbatim: album == nil ? artist : "\(artist), ")
                            .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    }
                    if let album {
                        Button(action: openAlbum) {
                            // Room for a finger, without pushing the lines apart.
                            Text(verbatim: album)
                                .padding(.vertical, 13)
                                .contentShape(Rectangle())
                        }
                        .padding(.vertical, -13)
                        .buttonStyle(.plain)
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                        .accessibilityHint(Text(NowPlayingStrings.openAlbum))
                    }
                }
                .words(15.5)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            heart
        }
        .frame(minHeight: 50)
        .task(id: environment.player.currentTrack?.trackID) {
            guard let track = environment.player.currentTrack else { return record = nil }
            record = await environment.record(of: track)
        }
    }

    @ViewBuilder
    private var heart: some View {
        if let id = environment.player.currentTrack?.trackID {
            let isFavourite = environment.favourites.contains(id)
            Button { environment.favourites.toggle(id) } label: {
                Image(systemName: isFavourite ? "heart.fill" : "heart")
                    .font(.system(size: 22))
                    .foregroundStyle(tokens.hifi.gold.dark.color)
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(MacAMPStrings.favourite))
            .accessibilityAddTraits(isFavourite ? .isSelected : [])
            .accessibilityIdentifier("player.favourite")
        }
    }

    private var album: String? {
        guard record?.albumId != nil, let title = record?.albumTitle, !title.isEmpty else { return nil }
        return title
    }

    private func openAlbum() {
        guard let id = record?.albumId else { return }
        Task {
            let found = try? await environment.database.writer.read { try AlbumRecord.fetchOne($0, key: id) }
            if let album = found ?? nil { onOpenAlbum(album) }
        }
    }
}
