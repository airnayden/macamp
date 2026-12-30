// SongStrip — the song that plays, along the foot of every screen. A tap opens the player.
import DesignSystem
import SwiftUI

struct SongStrip: View {
    /// On an iPad there is room for the wave and the key back.
    let isWide: Bool
    /// The player lies over it, and moves by itself.
    let isCovered: Bool
    let onOpen: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    static let height: CGFloat = 72

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    PlayingCover(side: 50)
                    words
                }
                .frame(maxWidth: isWide ? 260 : .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(MacAMPStrings.openPlayer))
            .accessibilityIdentifier("strip.open")
            if isWide { SongDisplay(style: .strip, isRunning: !isCovered) }
            TransportTube(
                width: isWide ? 200 : (tokens.look == .tube ? 124 : 112),
                height: isWide ? 54 : 46,
                hasPrevious: isWide
            )
        }
        .padding(.horizontal, 12)
        .frame(height: isWide ? 96 : Self.height)
        .overlay(alignment: .top) {
            if !isWide { ProgressLine(isRunning: !isCovered) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strip")
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let track = environment.player.currentTrack {
                Text(verbatim: track.shownTitle)
                    .modifier(SongTitleWords())
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = track.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .words(13.5)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
        }
        .lineLimit(1)
    }
}

/// How far the song has got, as a thin lit line on the edge of the strip.
private struct ProgressLine: View {
    let isRunning: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(glow.tube(for: scheme).color)
                .shadow(color: glow.high.color, radius: scheme == .dark ? 4 : 0)
                .frame(width: proxy.size.width * share)
        }
        .frame(height: 2)
        .onActiveTick(isActive: isRunning && environment.player.isPlaying, every: 0.5) {
            environment.player.refreshProgress()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var share: Double {
        let duration = environment.player.duration
        guard duration > 0 else { return 0 }
        return min(1, max(0, environment.player.elapsed / duration))
    }
}

/// The cover of the song that plays.
struct PlayingCover: View {
    let side: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @State private var image: CGImage?

    var body: some View {
        CoverFace(image: image, side: side, cornerRadius: 6)
            .task(id: environment.player.artwork?.contentHash) {
                image = await AlbumArtImage.decodeOffMain(environment.player.artwork?.data, maxPixel: Int(side * 3))
            }
    }
}
