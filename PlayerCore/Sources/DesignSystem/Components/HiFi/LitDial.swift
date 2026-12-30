import SwiftUI

/// The inks printed on the lit dial glass of the tube look.
public enum DialInk {
    public static let strong = ColorValue(hex: 0x4A2508).color
    public static let faint = ColorValue(hex: 0x6B3410, opacity: 0.42).color
    public static let red = ColorValue(hex: 0xC22B1A).color
}

public extension View {
    /// Puts the view on the glass of a lit radio dial in a brass frame. What stands on it is
    /// printed in ``DialInk``.
    func onLitDial(cornerRadius: CGFloat = 7) -> some View {
        background { LitDial(cornerRadius: cornerRadius) }
    }
}

public extension View {
    /// Turns the lights on behind what is chosen or playing, where the look has dials to light:
    /// everything in the view is printed in ``DialInk`` then.
    func litDial(_ isLit: Bool, cornerRadius: CGFloat = 7) -> some View {
        modifier(DialLight(isLit: isLit, cornerRadius: cornerRadius))
    }
}

private struct DialLight: ViewModifier {
    let isLit: Bool
    let cornerRadius: CGFloat

    @Environment(\.designTokens) private var tokens

    func body(content: Content) -> some View {
        let isOn = isLit && tokens.look == .tube
        content
            .designTokens(isOn ? tokens.onDial : tokens)
            .environment(\.isOnLitDial, isOn)
            .background { if isOn { LitDial(cornerRadius: cornerRadius) } }
    }
}

public extension EnvironmentValues {
    /// Whether the view stands on a lit dial already, and needs no light of its own.
    @Entry var isOnLitDial = false
}

/// Dial glass with a lamp behind it, framed in brass.
public struct LitDial: View {
    private let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = 7) {
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(
                EllipticalGradient(
                    stops: [
                        Gradient.Stop(color: ColorValue(hex: 0xFFF0CB).color, location: 0),
                        Gradient.Stop(color: ColorValue(hex: 0xF8D79C).color, location: 0.6),
                        Gradient.Stop(color: ColorValue(hex: 0xDDA558).color, location: 1),
                    ],
                    center: .init(x: 0.5, y: 0.62),
                    startRadiusFraction: 0,
                    endRadiusFraction: 0.72
                )
                .shadow(.inner(color: ColorValue(hex: 0x4A1E00, opacity: 0.6).color, radius: 6))
            )
            .overlay { shape.strokeBorder(ColorValue(hex: 0x1A0D05).color, lineWidth: 2) }
            .overlay { shape.inset(by: -1.5).strokeBorder(brass, lineWidth: 2) }
            .shadow(color: ColorValue(hex: 0xFF9A3D, opacity: 0.32).color, radius: 9)
            .accessibilityHidden(true)
    }

    private var brass: LinearGradient {
        LinearGradient(
            colors: [Brass.light.color, Brass.middle.color, Brass.dark.color],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// The end piece of a tube amplifier's case, in walnut.
public struct WalnutCheek: View {
    public init() {}

    public var body: some View {
        LinearGradient(
            stops: [
                Gradient.Stop(color: ColorValue(hex: 0x2A160B).color, location: 0),
                Gradient.Stop(color: ColorValue(hex: 0x6B4128).color, location: 0.3),
                Gradient.Stop(color: ColorValue(hex: 0x4A2A18).color, location: 0.7),
                Gradient.Stop(color: ColorValue(hex: 0x1E0F07).color, location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .overlay { grain }
        .overlay(alignment: .top) { ColorValue(hex: 0xD9A070, opacity: 0.5).color.frame(height: 1) }
        .accessibilityHidden(true)
    }

    /// Long wavering lines, the same on every drawing.
    private var grain: some View {
        Canvas { context, size in
            for index in 0 ..< max(3, Int(size.width / 3)) {
                let seed = Double((index * 7 + 3) % 11) / 11
                let left = size.width * (Double(index) + seed) / max(3, size.width / 3)
                var line = Path()
                line.move(to: CGPoint(x: left, y: 0))
                for step in 1 ... 12 {
                    let height = size.height * Double(step) / 12
                    line.addLine(to: CGPoint(x: left + sin(Double(step) * 0.8 + seed * 6) * 1.3, y: height))
                }
                context.stroke(
                    line,
                    with: .color(index.isMultiple(of: 3) ? .white.opacity(0.07) : .black.opacity(0.16 + seed * 0.2)),
                    lineWidth: 0.6 + seed * 0.7
                )
            }
        }
        .allowsHitTesting(false)
    }
}

#Preview("Dial") {
    HStack(spacing: 0) {
        WalnutCheek().frame(width: 24)
        SongWave(levels: (0 ..< 200).map { abs(sin(Float($0) / 9)) }, progress: 0.4, duration: 248, endLabel: "-2:26")
            .padding(.horizontal, 15)
            .frame(width: 420, height: 98)
            .onLitDial()
            .padding(20)
        WalnutCheek().frame(width: 24)
    }
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
