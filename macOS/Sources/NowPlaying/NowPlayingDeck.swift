// NowPlayingDeck — the cassette deck: a tape behind glass, its status line, two meters.
//
// Only `DeckTape` and `DeckLip` follow the clock, so a tick moves the reels and the gauge
// and redraws nothing else.
import CoreGraphics
import DesignSystem
import SwiftUI
import ViewModels

struct NowPlayingDeck: View {
    let measures: NowPlayingLayout.Deck
    let content: DeckModel.Content?
    let showsCover: Bool
    let onChooseTape: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            window
                .frame(height: measures.glassHeight)
            DeckLip(content: content, isNarrow: measures.width < 440, onChooseTape: onChooseTape)
                .frame(height: NowPlayingLayout.Deck.lipHeight)
                .padding(.top, NowPlayingLayout.Deck.lipGap)
            if measures.showsMeters {
                VUMetersView()
                    .frame(height: measures.meters.height)
                    // The lamps behind the dials light the metal around them a little.
                    .background {
                        HStack(spacing: NowPlayingLayout.Deck.meterGap) {
                            ForEach(0 ..< 2, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(.black)
                                    .shadow(color: ColorValue(hex: 0xFFAA5A, opacity: 0.3).color, radius: 11)
                            }
                        }
                    }
                    .padding(.top, NowPlayingLayout.Deck.meterGap)
                    .accessibilityHidden(true)
            }
        }
        .padding(NowPlayingLayout.Deck.padding)
        .frame(width: measures.width, height: measures.height)
        // The shadow belongs to the case alone. Around everything in it, it would be worked
        // out again with every move of a needle.
        .background {
            MetalSurface()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .compositingGroup()
                .shadow(color: .black.opacity(0.6), radius: 17, y: 14)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(NowPlayingStrings.deck))
        .accessibilityIdentifier("nowPlaying.deck")
    }

    private var window: some View {
        ZStack {
            if showsCover {
                DeckCover()
                    .aspectRatio(1, contentMode: .fit)
                    .padding(.vertical, NowPlayingLayout.Deck.glassPadding.height)
            } else {
                DeckTape(content: content)
                    .frame(width: measures.cassette.width, height: measures.cassette.height)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay { GlassShine().clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous)) }
        .onGlass()
    }
}

private struct DeckTape: View {
    let content: DeckModel.Content?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.coverGlow) private var glow

    var body: some View {
        CassetteView(
            face: face,
            side: content?.side ?? .front,
            played: content?.played(elapsed: environment.player.elapsed, duration: environment.player.duration) ?? 0,
            tapeID: content?.tapeID ?? "",
            isTurning: environment.player.isPlaying
        )
        .accessibilityElement()
        .accessibilityLabel(Text(NowPlayingStrings.cassette(face.title)))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("nowPlaying.cassette")
    }

    private var face: CassetteFace {
        CassetteFace(
            title: content?.title ?? "MacAMP",
            detail: content?.detail ?? "",
            label: content?.label ?? TapeLabel(glow: glow)
        )
    }
}

/// The cover, for whoever prefers it to a tape.
private struct DeckCover: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                tokens.hifi.keyBottom.dark.color
                Image(systemName: "music.note")
                    .font(.system(size: 64))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.6))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .task(id: environment.player.artwork?.contentHash) {
            image = await AlbumArtImage.decodeOffMain(environment.player.artwork?.data, maxPixel: 900)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(NowPlayingStrings.cover))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("nowPlaying.cover")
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

/// Which side is up, how much of it is left, and the key that turns the tape over.
private struct DeckLip: View {
    let content: DeckModel.Content?
    let isNarrow: Bool
    let onChooseTape: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 12) {
            HiFiLamp(isOn: environment.player.isPlaying)
            if let content, let position {
                Text(content.side == .front ? NowPlayingStrings.sideA : NowPlayingStrings.sideB)
                    .foregroundStyle(tokens.hifi.gold.dark.color)
                    .fixedSize()
                    .accessibilityIdentifier("nowPlaying.side")
                if !isNarrow { DeckGauge(share: position.share) }
                Text(NowPlayingStrings.timeLeft(SongWaveGeometry.clock(position.left)))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .fixedSize()
                if isNarrow { Spacer(minLength: 0) }
            } else {
                Text(NowPlayingStrings.noTape)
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
        return content.tape?.position(song: content.song, elapsed: environment.player.elapsed)
    }

    @ViewBuilder
    private var key: some View {
        if let content, let tape = content.tape {
            if let next = tape.firstSong(afterTurningFrom: content.side) {
                Button { environment.queue.play(content.songs[next]) } label: {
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
