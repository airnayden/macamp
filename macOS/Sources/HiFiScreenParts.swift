// HiFiScreenParts — what the screens are made of apart from their lists: cards, headings
// that stand on the open artwork, and what to say when there is nothing to show.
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
            .font(.system(size: 14, weight: .semibold))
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
        .font(.system(size: 13, weight: .semibold))
        .padding(.horizontal, 12)
    }
}

/// Golden words that lead somewhere, underlined under the pointer.
struct LinkButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .underline(isHovered)
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
    }
}

/// A line about what went wrong, or about what is worth knowing.
struct HiFiNotice: View {
    enum Kind { case hint, problem }

    let text: Text
    var kind = Kind.hint

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: kind == .problem ? "exclamationmark.triangle.fill" : "info.circle")
                .foregroundStyle((kind == .problem ? tokens.colors.danger : tokens.hifi.gold).resolve(scheme))
                .accessibilityHidden(true)
            text
                .foregroundStyle((kind == .problem ? tokens.hifi.text : tokens.hifi.label).resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13, weight: .medium))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Two lines that say what is missing and what to do about it.
struct HiFiNote: View {
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    var isCentred = false

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: isCentred ? .center : .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            if let message {
                Text(message)
                    .font(.system(size: 14))
                    .lineSpacing(2)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .multilineTextAlignment(isCentred ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A line on a card, in place of the rows or cards that would be there.
struct CardNote: View {
    let text: LocalizedStringResource

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ text: LocalizedStringResource) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 13.5))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .hiFiCard()
    }
}

/// A whole screen with nothing on it yet.
struct EmptyScreen<Action: View>: View {
    let icon: String
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    @ViewBuilder var action: Action

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .accessibilityHidden(true)
            HiFiNote(title: title, message: message, isCentred: true)
            action
        }
        .frame(maxWidth: 380)
        .padding(.horizontal, 32)
        .padding(.vertical, 28)
        .hiFiCard()
        .padding(ScreenMetrics.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
    }
}

extension EmptyScreen where Action == EmptyView {
    init(icon: String, title: LocalizedStringResource, message: LocalizedStringResource? = nil) {
        self.init(icon: icon, title: title, message: message) { EmptyView() }
    }
}

/// While a screen reads its first rows.
struct LoadingScreen: View {
    var body: some View {
        ProgressView()
            .controlSize(.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// How far something has got, in the lit segments of a tape deck's display.
struct SegmentBar: View, Animatable {
    var fraction: Double
    var height: CGFloat = 9
    /// As many wide segments, instead of as many narrow ones as fit.
    var segments: Int?

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.colorScheme) private var scheme

    private static let segment: CGFloat = 5
    private static let gap: CGFloat = 2

    nonisolated var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        let lit = glow.low.color
        let dark = scheme == .dark ? tokens.hifi.cellOff.color : tokens.hifi.veil.light.color.opacity(0.2)
        Canvas { context, size in
            let count = segments ?? max(1, Int((size.width + Self.gap) / (Self.segment + Self.gap)))
            let width = segments == nil ? Self.segment : size.width / CGFloat(count) - Self.gap
            let reached = Int((Double(count) * min(max(fraction, 0), 1)).rounded(.up))
            for index in 0 ..< count {
                let box = CGRect(
                    x: CGFloat(index) * (width + Self.gap),
                    y: 0,
                    width: width,
                    height: size.height
                )
                context.fill(Path(roundedRect: box, cornerRadius: 1), with: .color(index < reached ? lit : dark))
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(Text(min(max(fraction, 0), 1), format: .percent.precision(.fractionLength(0))))
    }
}
