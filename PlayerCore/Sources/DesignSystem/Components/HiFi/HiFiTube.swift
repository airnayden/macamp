import SwiftUI

/// The glass tube the player bar's keys sit in.
///
/// In the neon look it is one bent neon tube around them, lit in the cover's colour, or a
/// slim unlit one. In the tube look it is a glass tube between brass caps, and the lit one
/// has a glowing wire along its foot.
public struct HiFiTube: View {
    private let isLit: Bool
    private let isBright: Bool

    @Environment(\.designTokens) private var tokens

    /// - Parameters:
    ///   - isLit: whether it has a light of its own at all.
    ///   - isBright: turns that light up, for as long as something plays.
    public init(isLit: Bool, isBright: Bool = true) {
        self.isLit = isLit
        self.isBright = isBright
    }

    public var body: some View {
        Group {
            switch tokens.look {
            case .neon: NeonTube(isLit: isLit, isBright: isBright)
            case .tube: GlassTube(isLit: isLit, isBright: isBright)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The room its two ends need beside the keys.
    public static func endWidth(in look: HiFiLook) -> CGFloat {
        look == .tube ? GlassTube.cap + 4 : 10
    }
}

private struct NeonTube: View {
    /// How far the light goes beyond the tube.
    private static let reach: CGFloat = 20

    let isLit: Bool
    let isBright: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    var body: some View {
        if isLit {
            let light = glow.high.color
            let strength = (isBright ? 1 : 0.45) * (scheme == .dark ? 1 : 0.55)
            let rim = glow.tube(for: scheme).color
            // Drawn once into a picture, so its glow costs nothing while the music plays.
            Canvas { context, size in
                let box = CGRect(origin: .zero, size: size).insetBy(dx: Self.reach + 1.25, dy: Self.reach + 1.25)
                let tube = Path(roundedRect: box, cornerRadius: box.height / 2)
                for (width, blur, opacity) in [(9.0, 9.0, 0.6), (5.0, 3.0, 0.65)] {
                    var glowing = context
                    glowing.addFilter(.blur(radius: blur))
                    glowing.stroke(tube, with: .color(light.opacity(opacity * strength)), lineWidth: width)
                }
                context.stroke(tube, with: .color(rim), lineWidth: 2.5)
            }
            .padding(-Self.reach)
        } else {
            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: proxy.size.height / 2, style: .circular)
                    .strokeBorder(
                        tokens.hifi.textSoft.resolve(scheme).opacity(scheme == .dark ? 0.4 : 0.5),
                        lineWidth: 1.5
                    )
            }
        }
    }
}

private struct GlassTube: View {
    static let cap: CGFloat = 15

    let isLit: Bool
    let isBright: Bool

    @Environment(\.coverGlow) private var glow

    var body: some View {
        HStack(spacing: 0) {
            BrassCap()
            glass
            BrassCap().scaleEffect(x: -1)
        }
        .shadow(color: .black.opacity(0.55), radius: 6, y: 4)
    }

    private var glass: some View {
        Rectangle()
            .fill(LinearGradient(
                stops: [
                    Gradient.Stop(color: ColorValue(hex: 0x6A5442).color, location: 0),
                    Gradient.Stop(color: ColorValue(hex: 0x3A281C).color, location: 0.16),
                    Gradient.Stop(color: ColorValue(hex: 0x1C110A).color, location: 0.5),
                    Gradient.Stop(color: ColorValue(hex: 0x2B1A0F).color, location: 0.86),
                    Gradient.Stop(color: ColorValue(hex: 0x4A3322).color, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            ))
            .overlay(alignment: .top) {
                Capsule().fill(.white.opacity(0.16)).frame(height: 2).padding(.horizontal, 6).padding(.top, 5)
            }
            .overlay(alignment: .bottom) { if isLit { wire } }
            .padding(.vertical, 2)
    }

    private var wire: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [glow.high.color.opacity(0), glow.high.color.opacity(0.4)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 26)
            Capsule()
                .fill(glow.low.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.45).color)
                .frame(height: 2)
                .shadow(color: glow.high.color, radius: 5)
                .shadow(color: glow.high.color, radius: 2)
                .padding(.bottom, 9)
        }
        .opacity(isBright ? 1 : 0.4)
    }
}

/// The brass cap a glass tube ends in, turned on a lathe: bright along its middle.
private struct BrassCap: View {
    var body: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 7, bottomLeadingRadius: 7, bottomTrailingRadius: 2, topTrailingRadius: 2,
            style: .continuous
        )
        .fill(LinearGradient(stops: Brass.turned, startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .trailing) { Color.black.opacity(0.35).frame(width: 1) }
        .frame(width: GlassTube.cap)
    }
}

/// The brass of the tube look.
public enum Brass {
    public static let light = ColorValue(hex: 0xF6E6C6)
    public static let middle = ColorValue(hex: 0xC9A46A)
    public static let dark = ColorValue(hex: 0x6E5631)

    /// A round brass part, lit from above.
    public static let turned: [Gradient.Stop] = [
        Gradient.Stop(color: ColorValue(hex: 0x8E7043).color, location: 0),
        Gradient.Stop(color: light.color, location: 0.24),
        Gradient.Stop(color: middle.color, location: 0.55),
        Gradient.Stop(color: dark.color, location: 1),
    ]
}

/// A key inside a ``HiFiTube``: nothing but its symbol, which lights up.
public struct HiFiTubeKeyStyle: ButtonStyle {
    private let isLit: Bool

    /// - Parameter isLit: whether what it stands for is switched on.
    public init(isLit: Bool = false) {
        self.isLit = isLit
    }

    public func makeBody(configuration: Configuration) -> some View {
        TubeKey(isLit: isLit, isPressed: configuration.isPressed) { configuration.label }
    }
}

private struct TubeKey<Label: View>: View {
    let isLit: Bool
    let isPressed: Bool
    @ViewBuilder let label: Label

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.themePresentation) private var presentation
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        label
            .foregroundStyle(ink)
            .shadow(color: isLit && isEnabled ? glow.high.color.opacity(scheme == .dark ? 0.9 : 0) : .clear, radius: 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { if isEnabled { halo } }
            .contentShape(Rectangle())
            .scaleEffect(isPressed ? 0.9 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovered = $0 }
            .animation(presentation.reduceMotion ? nil : .easeOut(duration: 0.12), value: isPressed)
            .animation(presentation.reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }

    private var ink: Color {
        isLit ? glow.tube(for: scheme).color : tokens.hifi.text.resolve(scheme)
    }

    /// The light around a symbol that is on, and a faint one under the pointer.
    private var halo: some View {
        EllipticalGradient(
            colors: [glow.high.color.opacity(isLit ? 0.5 : 0.26), glow.high.color.opacity(0)],
            center: .center,
            startRadiusFraction: 0,
            endRadiusFraction: 0.5
        )
        .opacity(isLit || isHovered ? 1 : 0)
    }
}

#Preview("Tubes") {
    HStack(spacing: 30) {
        ForEach([true, false], id: \.self) { isLit in
            HStack(spacing: 0) {
                Button {} label: { Image(systemName: "backward.end") }.buttonStyle(HiFiTubeKeyStyle())
                Button {} label: { Image(systemName: "pause") }.buttonStyle(HiFiTubeKeyStyle(isLit: true))
            }
            .padding(.horizontal, 10)
            .frame(width: 216, height: 66)
            .background { HiFiTube(isLit: isLit) }
        }
    }
    .padding(40)
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
