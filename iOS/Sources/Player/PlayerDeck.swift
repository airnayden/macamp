// PlayerDeck — the tape that plays, behind glass in its deck; in the tube look the amplifier.
//
// It is as large as the room above the controls allows. Where there is plenty, as on an iPad,
// the two level meters stand below the tape.
import DesignSystem
import SwiftUI
import ViewModels

struct PlayerDeck: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @State private var deck = DeckModel()

    var body: some View {
        GeometryReader { proxy in
            Group {
                if tokens.look == .tube { amplifier(in: proxy.size) } else { cassette(in: proxy.size) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .task(id: DeckModel.key(environment)) { await deck.refresh(environment) }
    }

    private func amplifier(in size: CGSize) -> some View {
        // Its shadow and the tubes' light reach a little further than its picture.
        let aspect = Amplifier.size.height / Amplifier.size.width
        return AmplifierDeck(width: max(0, min(size.width - 8, (size.height - 14) / aspect)))
    }

    // MARK: Cassette

    private static let padding: CGFloat = 12
    private static let lip: CGFloat = 44
    private static let gap: CGFloat = 8

    private func cassette(in size: CGSize) -> some View {
        let around = Self.padding * 2 + Self.lip
        let tape = CassetteFace.size.height / CassetteFace.size.width
        let width = min(size.width - ScreenLayout.edge * 2, (size.height - around) / tape + Self.padding * 2)
        let glass = CGSize(width: max(0, width - Self.padding * 2), height: max(0, (width - Self.padding * 2) * tape))
        let meters = (glass.width - VUDial.gap) / 2 * VUDial.size.height / VUDial.size.width
        let showsMeters = settings.showVisualizer && size.height >= glass.height + around + Self.gap + meters
        return VStack(spacing: 0) {
            DeckTape(content: deck.content, identifier: "player.cassette")
                .frame(width: glass.width * 0.92, height: glass.height * 0.92)
                .behindDeckGlass()
                .frame(width: glass.width, height: glass.height)
            PlayerDeckLip(content: deck.content)
                .frame(height: Self.lip)
                .padding(.bottom, -Self.padding / 2)
            if showsMeters {
                VUMetersView()
                    .frame(height: meters)
                    .padding(.top, Self.gap)
                    .accessibilityHidden(true)
            }
        }
        .padding(Self.padding)
        .frame(width: max(0, width))
        .deckCase()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.deck")
    }
}

/// Which side is up, how much of it is left, and the key that turns the tape over.
private struct PlayerDeckLip: View {
    let content: DeckModel.Content?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 12) {
            if let content, let position {
                if content.tape?.cassette != .oneSide {
                    Text(content.side == .front ? NowPlayingStrings.sideA : NowPlayingStrings.sideB)
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                        .fixedSize()
                }
                DeckGauge(share: position.share)
                Text(NowPlayingStrings.timeLeft(SongWaveGeometry.clock(position.left)))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .fixedSize()
                if let next = content.tape?.firstSong(afterTurningFrom: content.side) {
                    Button { environment.queue.play(content.songs[next]) } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(tokens.hifi.gold.dark.color)
                    .padding(.trailing, -10)
                    .accessibilityLabel(Text(NowPlayingStrings.turnOver))
                    .accessibilityIdentifier("player.turnOver")
                }
            } else {
                HiFiLamp(isOn: environment.player.isPlaying)
                Text(NowPlayingStrings.noTape)
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .font(tokens.display(15))
    }

    private var position: Tape.Position? {
        guard let content else { return nil }
        return content.tape?.position(song: content.song, elapsed: environment.player.elapsed)
    }
}
