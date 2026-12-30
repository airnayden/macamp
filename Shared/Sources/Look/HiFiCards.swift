// HiFiCards — what the screens of both apps are made of apart from their lists: cards, headings
// that stand on the open artwork, and words beside a lamp.
import DesignSystem
import SwiftUI

extension View {
    /// A sheet of dark glass the artwork still shines through, for what is read rather than
    /// glanced at.
    func hiFiCard(cornerRadius: CGFloat = 12) -> some View {
        modifier(HiFiCard(cornerRadius: cornerRadius))
    }

    /// The card behind a row of a list whose rows together make up one card.
    func hiFiCardSlice(isFirst: Bool, isLast: Bool) -> some View {
        let beyond: CGFloat = 20
        return background {
            Color.clear
                .hiFiCard()
                .padding(.top, isFirst ? 0 : -beyond)
                .padding(.bottom, isLast ? 0 : -beyond)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Cutting it off hides what sticks out, but that would still take the clicks
                // meant for the row above and the row below.
                .allowsHitTesting(false)
        }
        .clipped()
    }

    /// A box of brushed metal standing on the artwork, for what is set or measured.
    func metalCase(cornerRadius: CGFloat = 12) -> some View {
        modifier(MetalCase(cornerRadius: cornerRadius))
    }
}

private struct MetalCase: ViewModifier {
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.background {
            MetalSurface()
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .compositingGroup()
                .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.2), radius: 12, y: 8)
        }
    }
}

private struct HiFiCard: ViewModifier {
    let cornerRadius: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(tokens.hifi.panel.resolve(scheme).opacity(reduceTransparency ? 1 : 0.8), in: shape)
            .overlay { shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1) }
    }
}

/// Names a part of a screen, straight on the artwork.
struct SectionHeading: View {
    /// What it takes up as a row of a list.
    static let rowHeight: CGFloat = 32

    let text: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ title: LocalizedStringResource) {
        text = Text(title)
    }

    init(verbatim title: String) {
        text = Text(verbatim: title)
    }

    var body: some View {
        text
            .font(tokens.heading(14))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .lineLimit(1)
            .shadow(color: scheme == .dark ? tokens.hifi.stage.dark.color.opacity(0.85) : .clear, radius: 2, y: 1)
            .wordShade(height: 30, fade: .around)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Words on a key beside its lamp.
struct LampWords: View {
    let text: Text
    let isLit: Bool
    var opensMenu = false
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 8) {
            HiFiLamp(isOn: isLit, size: 6)
            text.lineLimit(1)
            if opensMenu {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .opacity(0.7)
                    .accessibilityHidden(true)
            }
        }
        .font(.system(size: size, weight: .semibold))
        .padding(.horizontal, 12)
    }
}
