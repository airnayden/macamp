// DeckParts — the status line under a cassette deck. The deck itself is in `DeckCase`, which
// the iPhone has as well.
import DesignSystem
import SwiftUI
import ViewModels

/// Which side is up, if there are two, how much of it is left, and the key that turns the
/// tape over.
struct DeckLip: View {
    let content: DeckModel.Content?
    let isNarrow: Bool
    /// See ``DeckTape/isLive``.
    var isLive = true
    /// Handed the song the other side starts with.
    let onTurnOver: (Int) -> Void
    var onChooseTape: () -> Void = {}

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 12) {
            HiFiLamp(isOn: isLive && environment.player.isPlaying)
            if let content, let position {
                if content.tape?.cassette != .oneSide {
                    Text(content.side == .front ? NowPlayingStrings.sideA : NowPlayingStrings.sideB)
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                        .fixedSize()
                        .accessibilityIdentifier("nowPlaying.side")
                }
                if !isNarrow { DeckGauge(share: position.share) }
                Text(NowPlayingStrings.timeLeft(SongWaveGeometry.clock(position.left)))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .fixedSize()
                if isNarrow { Spacer(minLength: 0) }
            } else {
                Text(content?.tape?.songCount == 0 ? NowPlayingStrings.blankTape : NowPlayingStrings.noTape)
                    .foregroundStyle(tokens.hifi.gold.dark.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            key
        }
        .font(tokens.display(14))
    }

    private var position: Tape.Position? {
        guard let content else { return nil }
        return content.tape?.position(song: content.song, elapsed: isLive ? environment.player.elapsed : 0)
    }

    @ViewBuilder
    private var key: some View {
        if let content, let tape = content.tape {
            if let next = tape.firstSong(afterTurningFrom: content.side) {
                Button { onTurnOver(next) } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .semibold))
                        Text(NowPlayingStrings.turnOver)
                    }
                    .modifier(KeyWords())
                }
                .buttonStyle(HiFiKeyStyle(height: 32))
                .fixedSize()
                .pointingHandCursor()
                .help(Text(NowPlayingStrings.turnOverHelp))
                .accessibilityIdentifier("nowPlaying.turnOver")
            }
        } else {
            Button(action: onChooseTape) { Text(NowPlayingStrings.chooseTape).modifier(KeyWords()) }
                .buttonStyle(HiFiKeyStyle(height: 32))
                .fixedSize()
                .pointingHandCursor()
                .accessibilityIdentifier("nowPlaying.chooseTape")
        }
    }

    private struct KeyWords: ViewModifier {
        func body(content: Content) -> some View {
            content
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
        }
    }
}
