// DeckParts — what every cassette deck in the app is made of: the metal case, the glass, the
// tape behind it and the status line under it.
//
// Only `DeckTape` and `DeckLip` follow the clock, so a tick moves the reels and the gauge
// and redraws nothing else.
import DesignSystem
import SwiftUI
import ViewModels

extension View {
    /// The metal the deck stands in.
    ///
    /// The shadow belongs to the case alone. Around everything in it, it would be worked out
    /// again with every move of a needle.
    func deckCase() -> some View {
        background {
            MetalSurface()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .compositingGroup()
                .shadow(color: .black.opacity(0.6), radius: 17, y: 14)
        }
    }

    /// Fills the deck's window and lays the glass over it.
    func behindDeckGlass() -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(shape)
            .overlay { GlassShine().clipShape(shape) }
            .onGlass()
    }
}

struct DeckTape: View {
    let content: DeckModel.Content?
    /// Whether it is this tape that is playing, and not only lying in the deck.
    var isLive = true
    var identifier = "nowPlaying.cassette"

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.coverGlow) private var glow

    var body: some View {
        CassetteView(
            face: face,
            side: content?.side ?? .front,
            played: played,
            tapeID: content?.tapeID ?? "",
            isTurning: isLive && environment.player.isPlaying
        )
        .accessibilityElement()
        .accessibilityLabel(Text(NowPlayingStrings.cassette(face.title)))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier(identifier)
    }

    private var played: Double {
        guard isLive else { return 0 }
        return content?.played(elapsed: environment.player.elapsed, duration: environment.player.duration) ?? 0
    }

    private var face: CassetteFace {
        CassetteFace(
            title: content?.title ?? "MacAMP",
            detail: content?.detail ?? "",
            label: content?.label ?? TapeLabel(glow: glow),
            hasTwoSides: content?.tape.map { $0.cassette != .oneSide } ?? false
        )
    }
}

/// Two slanted streaks of light on the glass.
private struct GlassShine: View {
    var body: some View {
        LinearGradient(
            stops: [
                Gradient.Stop(color: .white.opacity(0), location: 0.22),
                Gradient.Stop(color: .white.opacity(0.07), location: 0.22),
                Gradient.Stop(color: .white.opacity(0.07), location: 0.33),
                Gradient.Stop(color: .white.opacity(0), location: 0.33),
                Gradient.Stop(color: .white.opacity(0), location: 0.36),
                Gradient.Stop(color: .white.opacity(0.05), location: 0.36),
                Gradient.Stop(color: .white.opacity(0.05), location: 0.4),
                Gradient.Stop(color: .white.opacity(0), location: 0.4),
            ],
            startPoint: UnitPoint(x: 0, y: 0.18),
            endPoint: UnitPoint(x: 1, y: 0.82)
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Status line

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
        .font(HiFiFont.display(14))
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

/// A row of small cells that light up from the left.
private struct DeckGauge: View {
    let share: Double

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow

    var body: some View {
        Canvas { context, size in
            let count = Int((size.width + 2) / 8)
            // Any time at all lights the first one.
            let lit = share > 0 ? max(1, Int((share * Double(count)).rounded())) : 0
            for cell in 0 ..< count {
                let box = CGRect(x: CGFloat(cell) * 8, y: 0, width: 6, height: size.height)
                context.fill(
                    Path(roundedRect: box, cornerRadius: 1),
                    with: .color(cell < lit ? glow.low.color : tokens.hifi.cellOff.color.opacity(0.75))
                )
            }
        }
        .frame(height: 8)
        .frame(minWidth: 40, maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}
