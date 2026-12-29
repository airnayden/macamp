// TapeShelf — the listener's playlists as cassettes. A click puts one in the deck.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct TapeShelf: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var times: [Int64: Double] = [:]

    var body: some View {
        let playlists = environment.playlists.playlists
        Group {
            if playlists.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text(MacAMPStrings.playlistsEmptyTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.dark.color)
                    Text(MacAMPStrings.playlistsEmptyMessage)
                        .font(.system(size: 14))
                        .foregroundStyle(tokens.hifi.textSoft.dark.color)
                }
                .padding(.horizontal, 26)
                .padding(.top, 8)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(playlists, id: \.playlist.id) { item in
                            TapeRow(item: item, seconds: item.playlist.id.flatMap { times[$0] } ?? 0)
                        }
                        if environment.playlists.hasMorePlaylists {
                            Color.clear
                                .frame(height: 1)
                                .task { try? await environment.playlists.loadMorePlaylists() }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }
                .fadesAtEnds(14)
            }
        }
        .task(id: playlists.map(\.trackCount)) { await loadTimes() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.tapes")
    }

    private func loadTimes() async {
        let profile = TrackRowActions(environment: environment).activeProfileId
        let found = try? await PlaylistRepository(environment.database).playingTimes(profileId: profile)
        guard !Task.isCancelled, let found else { return }
        times = found
    }
}

private struct TapeRow: View {
    let item: PlaylistWithTrackCount
    let seconds: Double

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var isHovered = false

    var body: some View {
        Button(action: play) {
            HStack(spacing: 16) {
                TapeIcon(label: .label(forPlaylist: item.playlist.id), width: 78)
                    .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: item.playlist.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.dark.color)
                    Text(verbatim: SongListStrings.summary(count: item.trackCount, seconds: seconds))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.dark.color)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isInTheDeck {
                    Text(NowPlayingStrings.inTheDeck)
                        .font(HiFiFont.display(13))
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                        .fixedSize()
                } else {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(tokens.hifi.text.dark.color)
                        .padding(.trailing, 4)
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 12)
            .padding(.vertical, 9)
            .background {
                if isHovered {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tokens.hifi.veil.dark.color.opacity(0.08))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item.trackCount == 0)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isInTheDeck ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("nowPlaying.tape")
    }

    private var isInTheDeck: Bool {
        guard let id = item.playlist.id else { return false }
        return environment.currentSource == .playlist(id: id)
    }

    /// The tape in the deck only stops and starts; putting it in again would rewind it.
    private func play() {
        guard let id = item.playlist.id else { return }
        guard !isInTheDeck else { return environment.player.togglePlayPause() }
        Task {
            let songs = await (try? PlaylistRepository(environment.database).songs(inPlaylist: id)) ?? []
            TrackRowActions(environment: environment).play(
                songs.map { TrackRef(record: $0) },
                startingAt: nil,
                source: .playlist(id: id)
            )
        }
    }
}
