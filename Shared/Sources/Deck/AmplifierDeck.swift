// AmplifierDeck — the tube look's full player: an amplifier with four large tubes on top, two
// level meters in its front and the cover between them.
//
// The case and the cold tubes are one still picture. What moves is the light in the tubes
// (see `TubeGlowView`) and the two needles.
import CoreGraphics
import DesignSystem
import SwiftUI

/// Places on the amplifier, in the units its picture is drawn in.
enum Amplifier {
    static let size = CGSize(width: 898, height: 536)

    /// The two meters' glass, and the room between them.
    static let meters = CGRect(x: 55, y: 323, width: 788, height: 138.1)
    static let meterGap: CGFloat = 244
    static let cover = CGRect(x: 386, y: 308, width: 126, height: 126)
    static let words = CGRect(x: 342, y: 444, width: 214, height: 72)

    static let glow = CGSize(width: 249, height: 327)
    static let smallGlow = CGSize(width: 99, height: 142)
    /// Where the lit pictures of the four large tubes lie, and that of the small one.
    static let glowPlaces: [CGRect] = [99.2, 230.3, 418.7, 549.8].map {
        CGRect(origin: CGPoint(x: $0, y: -25), size: glow)
    } + [CGRect(origin: CGPoint(x: 399.5, y: 145), size: smallGlow)]
}

struct AmplifierDeck: View {
    let width: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let unit = width / Amplifier.size.width
        ZStack(alignment: .topLeading) {
            Image("TubeAmplifier")
                .resizable()
                .accessibilityHidden(true)
            TubeGlowView(moves: settings.lightsFollowMusic && !reduceMotion)
                .accessibilityHidden(true)
            VUMetersView(
                gap: Amplifier.meterGap * unit,
                isListening: environment.player.isPlaying && settings.showVisualizer
            )
            .placed(Amplifier.meters, unit)
            .accessibilityHidden(true)
            AmplifierCover()
                .placed(Amplifier.cover, unit)
            AmplifierWords(unit: unit)
                .placed(Amplifier.words, unit)
        }
        .frame(width: width, height: Amplifier.size.height * unit, alignment: .topLeading)
        .background(alignment: .bottom) {
            Ellipse()
                .fill(RadialGradient(
                    colors: [.black.opacity(0.7), .black.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: width / 2
                ))
                .frame(height: 60 * unit)
                .offset(y: 26 * unit)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(NowPlayingStrings.amplifier))
        .accessibilityIdentifier("nowPlaying.amplifier")
    }
}

private extension View {
    func placed(_ place: CGRect, _ unit: CGFloat) -> some View {
        frame(width: place.width * unit, height: place.height * unit)
            .offset(x: place.minX * unit, y: place.minY * unit)
    }
}

private struct AmplifierCover: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var image: CGImage?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Color.clear
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                } else {
                    tokens.hifi.glass.color
                    Image(systemName: "music.note")
                        .font(.system(size: 34))
                        .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.6))
                }
            }
            .clipShape(shape)
            .overlay { shape.inset(by: -2).strokeBorder(tokens.hifi.glassBorder.color, lineWidth: 2) }
            .overlay { shape.inset(by: -4).strokeBorder(Brass.middle.color, lineWidth: 2) }
            .task(id: environment.player.artwork?.contentHash) {
                image = await AlbumArtImage.decodeOffMain(environment.player.artwork?.data, maxPixel: 420)
            }
            .accessibilityElement()
            .accessibilityLabel(Text(NowPlayingStrings.cover))
            .accessibilityAddTraits(.isImage)
    }
}

private struct AmplifierWords: View {
    let unit: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        // The panel beside it says all of this too, and that is the one VoiceOver reads.
        VStack(spacing: 2 * unit) {
            if let track = environment.player.currentTrack {
                Text(verbatim: track.title ?? track.url.deletingPathExtension().lastPathComponent)
                    .font(tokens.heading(max(13, 22 * unit)))
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .minimumScaleFactor(0.6)
                if let artist = track.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: max(11, 14 * unit), weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.dark.color)
                }
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }
}
