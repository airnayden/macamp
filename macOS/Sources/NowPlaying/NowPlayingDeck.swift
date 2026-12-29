// NowPlayingDeck — the cassette deck: a tape behind glass, its status line, two meters.
import CoreGraphics
import DesignSystem
import SwiftUI
import ViewModels

struct NowPlayingDeck: View {
    let measures: NowPlayingLayout.Deck
    let content: DeckModel.Content?
    let showsCover: Bool
    let onChooseTape: () -> Void

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        VStack(spacing: 0) {
            window
                .frame(height: measures.glassHeight)
            DeckLip(
                content: content,
                isNarrow: measures.width < 440,
                onTurnOver: { song in content.map { environment.queue.play($0.songs[song]) } },
                onChooseTape: onChooseTape
            )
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
        .deckCase()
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
        .behindDeckGlass()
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
