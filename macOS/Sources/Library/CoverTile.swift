// CoverTile — an album or an artist in a grid: the picture, the name, and a play button
// that shows up under the pointer.
import DesignSystem
import SwiftUI

struct CoverTile: View {
    enum Shape { case square, round }

    let title: String
    let subtitle: String?
    var shape = Shape.square
    let icon: String
    var isPicked = false
    /// How many songs or albums the tile stands for. The cover is looked for again when it
    /// changes: a half-imported album may not have shown its cover yet.
    var contentCount = 0
    /// Handed whether a missing cover may be looked up online.
    let artwork: (_ online: Bool) async -> CGImage?
    let onOpen: () -> Void
    let onPlay: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var image: CGImage?
    @State private var isHovered = false

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: shape == .round ? .center : .leading, spacing: 0) {
                picture
                VStack(alignment: shape == .round ? .center : .leading, spacing: 1) {
                    Text(verbatim: title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle((isPicked ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                        .help(Text(verbatim: title))
                    // A blank keeps the rows level where only some albums have an artist.
                    Text(verbatim: subtitle.flatMap { $0.isEmpty ? nil : $0 } ?? " ")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
                .captionShade(scheme)
                .padding(.top, 9)
            }
            .lineLimit(1)
            .shadow(color: wordShadow, radius: 2, y: 1)
            .frame(maxWidth: .infinity, alignment: shape == .round ? .center : .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture(count: 2).onEnded(onPlay))
        .overlay(alignment: .topTrailing) {
            if isHovered { playButton.transition(.opacity) }
        }
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .pointingHandCursor()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityAction(named: Text(MacAMPStrings.menuPlay), onPlay)
        .task(id: ArtworkKey(isOnline: settings.onlineCoversEnabled, contentCount: contentCount)) {
            let found = await artwork(settings.onlineCoversEnabled)
            guard !Task.isCancelled else { return }
            image = found
        }
    }

    private struct ArtworkKey: Hashable {
        let isOnline: Bool
        let contentCount: Int
    }

    private var outline: AnyShape {
        shape == .round ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private var picture: some View {
        outline
            .fill(tokens.hifi.panel.resolve(scheme).opacity(0.86))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 30))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                }
            }
            .clipShape(outline)
            .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.22), radius: 9, y: 5)
            .overlay {
                if isPicked {
                    outline
                        .stroke(tokens.hifi.gold.resolve(scheme), lineWidth: 2)
                        .padding(-4)
                } else if image == nil {
                    outline.stroke(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1)
                }
            }
    }

    private var playButton: some View {
        Button(action: onPlay) {
            Image(systemName: "play.fill")
                .font(.system(size: 14))
                .foregroundStyle(tokens.hifi.onPrimary.resolve(scheme))
                .offset(x: 1)
                .frame(width: 38, height: 38)
                .background(tokens.hifi.primary.resolve(scheme), in: Circle())
                .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(8)
        .help(Text(MacAMPStrings.menuPlay))
        .accessibilityLabel(Text(MacAMPStrings.menuPlay))
    }

    /// The name stands on the open artwork, so at night it brings its own edge.
    private var wordShadow: Color {
        scheme == .dark ? tokens.hifi.stage.dark.color.opacity(0.9) : .clear
    }
}

/// The grid both screens lay their tiles out in.
enum CoverGrid {
    static let tileWidth: CGFloat = 146
    static let gap: CGFloat = 20
    static let rowGap: CGFloat = 22
    static let columns = [GridItem(.adaptive(minimum: tileWidth), spacing: gap, alignment: .top)]
}

extension View {
    /// The name under a picture. The dark theme makes do with a shadow, but the light one's
    /// artwork has dark outlines that run straight through the words.
    func captionShade(_ scheme: ColorScheme) -> some View {
        wordShade(scheme == .light, height: 50, fade: .around)
    }
}
