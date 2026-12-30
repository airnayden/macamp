// DeckCase — what every cassette deck in the app is made of: the metal case, the glass, the
// tape behind it and the gauge that shows how far it has got.
//
// Only what follows the clock is drawn again with it: a tick moves the reels and the gauge
// and nothing else.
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

/// A row of small cells that light up from the left.
struct DeckGauge: View {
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
