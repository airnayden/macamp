// NowPlayingPanel — the glass beside the deck: the song, and its lyrics, what comes next
// or the listener's tapes.
import DesignSystem
import Persistence
import SwiftUI

struct NowPlayingPanel: View {
    let size: CGSize
    let lyricSize: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        @Bindable var state = nav.nowPlaying
        VStack(alignment: .leading, spacing: 0) {
            head(tab: $state.tab)
                .padding(.horizontal, 26)
                .padding(.bottom, 14)
            Group {
                switch state.tab {
                case .lyrics: NowPlayingLyrics(size: lyricSize)
                case .upNext: UpNextList()
                case .tapes: TapeShelf()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.top, 22)
        .frame(width: size.width, height: size.height, alignment: .top)
        .background { glass }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.panel")
    }

    /// Side by side where they fit, the switch under the title where they do not.
    private func head(tab: Binding<NowPlayingTab>) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) {
                NowPlayingSong()
                    .frame(minWidth: 170, maxWidth: .infinity, alignment: .leading)
                switcher(tab)
            }
            VStack(alignment: .leading, spacing: 12) {
                NowPlayingSong()
                switcher(tab)
            }
        }
    }

    private func switcher(_ tab: Binding<NowPlayingTab>) -> some View {
        HiFiSegments(NowPlayingStrings.tabs, selection: tab, choices: [
            .init(.lyrics, MacAMPStrings.panelLyrics, identifier: "nowPlaying.tab.lyrics"),
            .init(.upNext, NowPlayingStrings.upNext, identifier: "nowPlaying.tab.upNext"),
            .init(.tapes, NowPlayingStrings.tapes, identifier: "nowPlaying.tab.tapes"),
        ])
    }

    private var glass: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return shape
            .fill(tokens.hifi.panel.dark.color.opacity(reduceTransparency ? 1 : 0.8))
            .overlay { shape.strokeBorder(tokens.hifi.veil.dark.color.opacity(0.12), lineWidth: 1) }
    }
}

/// Title, artist and album of the song that is playing.
private struct NowPlayingSong: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @State private var record: TrackRecord?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: title)
                .font(.system(size: 25, weight: .semibold))
                .tracking(-0.4)
                .foregroundStyle(tokens.hifi.text.dark.color)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .help(Text(verbatim: title))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("nowPlaying.title")
            HStack(spacing: 0) {
                if let artist, !artist.isEmpty {
                    ArtistLink(name: artist, artistId: record?.artistId)
                        .hiFiInk()
                        .accessibilityIdentifier("nowPlaying.artist")
                    if hasAlbum {
                        Text(verbatim: ", ").foregroundStyle(tokens.hifi.textSoft.dark.color)
                    }
                }
                if let album = record?.albumTitle, let id = record?.albumId, hasAlbum {
                    AlbumLink(title: album) { nav.openAlbum(id) }
                }
            }
            .font(.system(size: 14, weight: .medium))
            .lineLimit(1)
        }
        .task(id: environment.player.currentTrack?.trackID) { await load() }
    }

    private var title: String {
        guard let track = environment.player.currentTrack else { return String(localized: MacAMPStrings.notPlaying) }
        return track.title ?? track.url.deletingPathExtension().lastPathComponent
    }

    private var artist: String? {
        environment.player.currentTrack?.artist
    }

    private var hasAlbum: Bool {
        record?.albumId != nil && record?.albumTitle?.isEmpty == false
    }

    private func load() async {
        guard let id = environment.player.currentTrack?.trackID else {
            record = nil
            return
        }
        let found = try? await environment.database.writer.read { try TrackRecord.fetchOne($0, key: id) }
        guard !Task.isCancelled else { return }
        record = found
    }
}

private struct AlbumLink: View {
    let title: String
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .fontWeight(.semibold)
                .underline(isHovered)
                .foregroundStyle((isHovered ? tokens.hifi.text : tokens.hifi.gold).dark.color)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .help(Text(verbatim: title))
        .accessibilityIdentifier("nowPlaying.album")
    }
}
