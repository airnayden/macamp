import SwiftUI

/// A sheet of brushed metal: black in dark appearance, silver in light.
///
/// Opaque on purpose, so reduce-transparency needs no second form.
public struct MetalSurface: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    public init() {}

    public var body: some View {
        let colors = tokens.hifi
        LinearGradient(
            stops: [
                Gradient.Stop(color: colors.metalTop.resolve(scheme), location: 0),
                Gradient.Stop(color: colors.metalMiddle.resolve(scheme), location: 0.48),
                Gradient.Stop(color: colors.metalBottom.resolve(scheme), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay { grain }
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                colors.edge.resolve(scheme).frame(height: 1)
                colors.sheen.resolve(scheme).frame(height: 1)
            }
        }
        .accessibilityHidden(true)
    }

    private var grain: some View {
        let shade = tokens.hifi.grain.resolve(scheme)
        // Brushed upwards, or along the front of the amplifier.
        let isLevel = tokens.look == .tube
        return Canvas { context, size in
            var lines = Path()
            guard !isLevel else {
                for row in stride(from: 0, to: size.height, by: 3) {
                    lines.addRect(CGRect(x: 0, y: row, width: size.width, height: 1))
                }
                return context.fill(lines, with: .color(shade))
            }
            for column in stride(from: 0, to: size.width, by: 3) {
                lines.addRect(CGRect(x: column, y: 0, width: 1, height: size.height))
            }
            context.fill(lines, with: .color(shade))
        }
        .allowsHitTesting(false)
    }
}

public extension View {
    /// Puts the view behind black display glass and switches it to the dark colours.
    func onGlass(cornerRadius: CGFloat = 8) -> some View {
        modifier(GlassPanel(cornerRadius: cornerRadius))
    }
}

public extension EnvironmentValues {
    /// Night or day in front of the glass a view stands on, for a popover that opens from it.
    @Entry var schemeAroundGlass: ColorScheme?
}

private struct GlassPanel: ViewModifier {
    let cornerRadius: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let colors = tokens.hifi
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .environment(\.colorScheme, .dark)
            .environment(\.schemeAroundGlass, scheme)
            .background {
                shape
                    .fill(colors.glass.color.shadow(.inner(color: .black, radius: 5, y: 2)))
                    .overlay {
                        shape.strokeBorder(
                            LinearGradient(
                                stops: [
                                    Gradient.Stop(color: colors.glassBorder.color, location: 0.8),
                                    Gradient.Stop(color: colors.glassLip.color, location: 1),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                    }
            }
    }
}

/// A small indicator lamp.
public struct HiFiLamp: View {
    private let isOn: Bool
    private let tint: Color?
    private let size: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    /// - Parameter tint: the lit colour; the cover's own colour when `nil`.
    public init(isOn: Bool, tint: Color? = nil, size: CGFloat = 7) {
        self.isOn = isOn
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        if tokens.look == .tube { jewel } else { lamp }
    }

    /// A cut glass jewel in a brass ring.
    private var jewel: some View {
        let bright = tint ?? glow.high.color
        return Circle()
            .fill(RadialGradient(
                colors: isOn
                    ? [ColorValue(hex: 0xFFF6DC).color, bright, ColorValue(hex: 0xB4460C).color]
                    : [ColorValue(hex: 0x8A6240).color, ColorValue(hex: 0x4A2A14).color, tokens.hifi.lampOff.color],
                center: UnitPoint(x: 0.38, y: 0.32),
                startRadius: 0,
                endRadius: size * 0.75
            ))
            .frame(width: size, height: size)
            .background { Circle().fill(Brass.middle.color.opacity(isOn ? 1 : 0.6)).padding(-1.5) }
            .shadow(color: isOn ? bright.opacity(0.8) : .clear, radius: isOn ? 5 : 0)
            .accessibilityHidden(true)
    }

    private var lamp: some View {
        let lit = tint ?? glow.high.color
        return Circle()
            .fill(isOn ? lit : tokens.hifi.lampOff.color)
            .overlay {
                // A lit lamp needs an outline only on silver, where its glow is lost.
                if !isOn || scheme == .light {
                    Circle().strokeBorder(
                        isOn ? tokens.hifi.text.light.color.opacity(0.45) : tokens.hifi.lampRing.color,
                        lineWidth: 1
                    )
                }
            }
            .shadow(color: isOn ? lit : .clear, radius: isOn ? 4 : 0)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
