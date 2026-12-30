import SwiftUI

/// The controls that stand on the artwork: a see-through box with a thin outline, and
/// the one filled button a screen may have.
public enum HiFiControlMetrics {
    public static let height: CGFloat = 34
    /// For a finger instead of a pointer.
    public static let touchHeight: CGFloat = 44
    public static let cornerRadius: CGFloat = 8
}

public extension View {
    /// The see-through box around a field or a menu.
    ///
    /// - Parameter isActive: draws the outline in gold, for a field being typed in.
    func hiFiControl(
        isActive: Bool = false,
        isHovered: Bool = false,
        height: CGFloat = HiFiControlMetrics.height
    ) -> some View {
        modifier(HiFiControlBox(isActive: isActive, isHovered: isHovered, height: height))
    }
}

private struct HiFiControlBox: ViewModifier {
    let isActive: Bool
    let isHovered: Bool
    let height: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: HiFiControlMetrics.cornerRadius, style: .continuous)
        content
            .frame(height: height)
            .background {
                shape
                    .fill(tokens.hifi.panel.resolve(scheme).opacity(reduceTransparency ? 1 : 0.76))
                    .overlay { shape.strokeBorder(outline, lineWidth: 1) }
                    // Behind the content, not around it: a shape around it would become the
                    // size of whatever is inside, and a button in the field as large as the field.
                    .contentShape(shape)
            }
    }

    private var outline: Color {
        isActive
            ? tokens.hifi.gold.resolve(scheme)
            : tokens.hifi.veil.resolve(scheme).opacity(isHovered ? 0.34 : 0.18)
    }
}

/// A button on the artwork.
///
/// `.outlined` is the usual one; `.primary` is filled and stands for the single thing
/// most listeners came to the screen for, so a screen has one at most.
public struct HiFiControlStyle: ButtonStyle {
    public enum Tone: Sendable { case outlined, primary }

    private let tone: Tone
    private let isIconOnly: Bool
    private let fillsWidth: Bool
    private let height: CGFloat

    /// - Parameter fillsWidth: takes all the room there is instead of what its words need.
    public init(
        tone: Tone = .outlined,
        isIconOnly: Bool = false,
        fillsWidth: Bool = false,
        height: CGFloat = HiFiControlMetrics.height
    ) {
        self.tone = tone
        self.isIconOnly = isIconOnly
        self.fillsWidth = fillsWidth
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        HiFiControlFace(
            tone: tone,
            isIconOnly: isIconOnly,
            fillsWidth: fillsWidth,
            height: height,
            isPressed: configuration.isPressed
        ) {
            configuration.label
        }
    }
}

private struct HiFiControlFace<Label: View>: View {
    let tone: HiFiControlStyle.Tone
    let isIconOnly: Bool
    let fillsWidth: Bool
    let height: CGFloat
    let isPressed: Bool
    @ViewBuilder let label: Label

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        face
            .opacity(isEnabled ? (isPressed ? 0.8 : 1) : 0.5)
            .onHover { isHovered = $0 }
    }

    @ViewBuilder
    private var face: some View {
        let words = label
            .font(.system(
                size: height >= HiFiControlMetrics.touchHeight ? 15 : 13,
                weight: tone == .primary ? .bold : .semibold
            ))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, isIconOnly ? 0 : 13)
            .frame(width: isIconOnly ? height : nil)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
        if tone == .primary {
            words
                .foregroundStyle(tokens.hifi.onPrimary.resolve(scheme))
                .frame(height: height)
                .background(
                    (isHovered ? tokens.hifi.primaryHover : tokens.hifi.primary).resolve(scheme),
                    in: RoundedRectangle(cornerRadius: HiFiControlMetrics.cornerRadius, style: .continuous)
                )
        } else {
            words
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .hiFiControl(isHovered: isHovered && isEnabled, height: height)
        }
    }
}

#Preview("Controls") {
    HStack {
        Button {} label: { Image(systemName: "sidebar.trailing") }
            .buttonStyle(HiFiControlStyle(isIconOnly: true))
        Button {} label: { Text(DesignSystemStrings.volumeLabel) }
            .buttonStyle(HiFiControlStyle())
        Button {} label: { Text(DesignSystemStrings.volumeLabel) }
            .buttonStyle(HiFiControlStyle(tone: .primary))
    }
    .padding(40)
    .background(HiFiColors.standard.stage.dark.color)
    .preferredColorScheme(.dark)
}
