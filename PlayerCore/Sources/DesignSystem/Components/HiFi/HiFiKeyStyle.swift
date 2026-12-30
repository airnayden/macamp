import SwiftUI

/// A square hi-fi key: a raised metal cap that sinks a little when pressed.
///
/// `.live` is the one key lit from inside with the cover's colour — play / pause.
/// `isLit` only colours the glyph, for keys that stay switched on (shuffle, repeat).
public struct HiFiKeyStyle: ButtonStyle {
    public enum Tone: Sendable { case metal, live }

    private let tone: Tone
    private let isLit: Bool
    private let width: CGFloat?
    private let height: CGFloat

    /// - Parameter width: a fixed width, or `nil` to fill what the parent offers.
    public init(tone: Tone = .metal, isLit: Bool = false, width: CGFloat? = nil, height: CGFloat = 38) {
        self.tone = tone
        self.isLit = isLit
        self.width = width
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        HiFiKeyCap(tone: tone, isLit: isLit, width: width, height: height, isPressed: configuration.isPressed) {
            configuration.label
        }
    }
}

private struct HiFiKeyCap<Label: View>: View {
    let tone: HiFiKeyStyle.Tone
    let isLit: Bool
    let width: CGFloat?
    let height: CGFloat
    let isPressed: Bool
    @ViewBuilder let label: Label

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.themePresentation) private var presentation
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    private let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)

    var body: some View {
        label
            .foregroundStyle(ink)
            .frame(maxWidth: width == nil ? .infinity : nil, maxHeight: .infinity)
            .frame(width: width, height: height)
            .background { cap }
            .contentShape(shape)
            .offset(y: isPressed ? 1 : 0)
            .onHover { isHovered = $0 }
            .animation(presentation.reduceMotion ? nil : .easeOut(duration: 0.12), value: isPressed)
    }

    private var ink: Color {
        guard isEnabled else { return tokens.hifi.textSoft.resolve(scheme).opacity(0.55) }
        if tone == .live { return tokens.hifi.liveInk.color }
        return isLit ? glow.glyph(for: scheme).color : tokens.hifi.text.resolve(scheme)
    }

    @ViewBuilder
    private var cap: some View {
        if tone == .live, isEnabled {
            shape
                .fill(isHovered ? glow.high.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.12).color : glow.high
                    .color)
                .overlay { rim(top: glow.high.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.4).color) }
                .shadow(color: glow.high.color.opacity(scheme == .dark ? 0.46 : 0), radius: 10)
                .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: isPressed ? 1 : 2.5, y: isPressed ? 1 : 2)
        } else {
            shape
                .fill(LinearGradient(colors: capColors, startPoint: .top, endPoint: .bottom))
                .overlay { rim(top: tokens.hifi.keyEdge.resolve(scheme)) }
                .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: isPressed ? 1 : 2.5, y: isPressed ? 1 : 2)
        }
    }

    private var capColors: [Color] {
        let colors = tokens.hifi
        return isHovered && isEnabled
            ? [colors.keyHoverTop.resolve(scheme), colors.keyHoverBottom.resolve(scheme)]
            : [colors.keyTop.resolve(scheme), colors.keyBottom.resolve(scheme)]
    }

    /// The cap's outline: a bright top edge that catches the light, a dark one below.
    private func rim(top: Color) -> some View {
        shape.strokeBorder(
            LinearGradient(
                stops: [
                    Gradient.Stop(color: top, location: 0),
                    Gradient.Stop(color: tokens.hifi.keyBorder.resolve(scheme), location: 0.16),
                ],
                startPoint: .top,
                endPoint: .bottom
            ),
            lineWidth: 1
        )
    }
}
