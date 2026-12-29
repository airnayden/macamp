import DesignSystem
import Persistence
import SwiftUI

/// The small cover at the start of a song row, which is also its play button.
struct SongCover: View {
    let track: TrackRecord
    let isCurrent: Bool
    let isPlaying: Bool
    let isRowHovered: Bool
    let onPlay: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loaded: CGImage?

    private let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)

    var body: some View {
        Button(action: onPlay) {
            face
                .frame(width: SongColumns.coverSize, height: SongColumns.coverSize)
                .overlay { mark }
                .clipShape(shape)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(label))
        .accessibilityLabel(Text(label))
        .task(id: loadKey) { await load() }
    }

    @ViewBuilder
    private var face: some View {
        if let image = loaded ?? environment.songCovers.cached(key) {
            Image(decorative: image, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Image(systemName: "music.note")
                .font(.system(size: 14))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tokens.hifi.panel.resolve(scheme).opacity(0.8))
                .overlay { shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1) }
        }
    }

    /// A play sign under the pointer; moving bars on the song that is playing.
    @ViewBuilder
    private var mark: some View {
        if isCurrent || isRowHovered {
            ZStack {
                tokens.hifi.stage.dark.color.opacity(0.62)
                if isRowHovered {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(tokens.hifi.text.dark.color)
                } else {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(CoverGlow.macAMP.glyph(for: .dark).color)
                        .symbolEffect(
                            .variableColor.iterative.reversing,
                            isActive: isPlaying && !reduceMotion
                        )
                        .accessibilityLabel(Text(MacAMPStrings.nowPlayingIndicator))
                }
            }
        }
    }

    private var label: LocalizedStringResource {
        isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay
    }

    private var key: SongCoverStore.Key {
        SongCoverStore.Key(track)
    }

    private struct LoadKey: Hashable {
        let key: SongCoverStore.Key
        /// Editing a song's tags rewrites its file, and its cover may be another one.
        let modified: Double?
        let revision: Int
        let online: Bool
    }

    private var loadKey: LoadKey {
        LoadKey(
            key: key,
            modified: track.mtime,
            revision: environment.libraryFolders.revision,
            online: settings.onlineCoversEnabled
        )
    }

    private func load() async {
        if environment.songCovers.cached(key) == nil {
            // A row that is only flying past never gets as far as reading a file.
            try? await Task.sleep(for: .milliseconds(90))
            guard !Task.isCancelled else { return }
        }
        let image = await environment.songCover(for: track, online: settings.onlineCoversEnabled)
        guard !Task.isCancelled else { return }
        loaded = image
    }
}
