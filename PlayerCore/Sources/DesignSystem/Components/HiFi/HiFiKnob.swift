import SwiftUI

/// The arithmetic of a rotary knob, kept off the view so it can be tested directly.
public enum HiFiKnobGeometry {
    /// Marks around the knob.
    public static let markCount = 28
    /// The knob turns from −135° (all the way down) to +135°.
    public static let halfTurn = 135.0
    /// How far the pointer travels for a full turn.
    public static let dragLength = 160.0

    /// Pointer angle in degrees, `0` pointing straight up.
    public static func angle(for value: Double) -> Double {
        value.clampedUnit * halfTurn * 2 - halfTurn
    }

    /// Marks lit for `value`. Any sound at all lights at least one; only silence is dark.
    public static func litMarks(for value: Double) -> Int {
        let clamped = value.clampedUnit
        guard clamped > 0 else { return 0 }
        return max(1, Int((clamped * Double(markCount)).rounded()))
    }

    /// The value after the pointer moved by `translation`: up or right turns it up.
    public static func value(from start: Double, translation: CGSize) -> Double {
        (start + (translation.width - translation.height) / dragLength).clampedUnit
    }
}

/// A round metal knob with a ring of lamps, for volume.
///
/// Drag up or right to turn it up, down or left to turn it down. It is one adjustable
/// element for VoiceOver, with a percentage value.
public struct HiFiKnob: View {
    @Binding private var value: Double
    private let label: LocalizedStringResource
    private let diameter: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    /// Where the knob stood when the current drag began.
    @State private var dragStart: Double?

    public init(value: Binding<Double>, label: LocalizedStringResource, diameter: CGFloat = 88) {
        _value = value
        self.label = label
        self.diameter = diameter
    }

    public var body: some View {
        ZStack {
            ring
            cap.padding(diameter * 0.13)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { gesture in
                    let start = dragStart ?? value
                    if dragStart == nil { dragStart = start }
                    value = HiFiKnobGeometry.value(from: start, translation: gesture.translation)
                }
                .onEnded { _ in dragStart = nil }
        )
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value.clampedUnit, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = (value + 0.05).clampedUnit
            case .decrement: value = (value - 0.05).clampedUnit
            @unknown default: break
            }
        }
    }

    private var ring: some View {
        let lit = HiFiKnobGeometry.litMarks(for: value)
        let litColor = glow.high.color
        let darkColor = tokens.hifi.knobMark.resolve(scheme)
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2
            let step = HiFiKnobGeometry.halfTurn * 2 / Double(HiFiKnobGeometry.markCount - 1)
            for index in 0 ..< HiFiKnobGeometry.markCount {
                let radians = (Double(index) * step - HiFiKnobGeometry.halfTurn - 90) * .pi / 180
                let direction = CGPoint(x: cos(radians), y: sin(radians))
                var mark = Path()
                mark.move(to: CGPoint(
                    x: center.x + direction.x * outer * 0.88,
                    y: center.y + direction.y * outer * 0.88
                ))
                mark.addLine(to: CGPoint(
                    x: center.x + direction.x * outer * 0.98,
                    y: center.y + direction.y * outer * 0.98
                ))
                context.stroke(mark, with: .color(index < lit ? litColor : darkColor), lineWidth: 1.9)
            }
        }
    }

    /// The cap is black metal in both appearances, like the glass.
    private var cap: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            ZStack {
                Circle().fill(Self.brass)
                    .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: 5, y: 5)
                Circle().fill(Self.turnedMetal).padding(1)
                Circle()
                    .fill(LinearGradient(
                        colors: [ColorValue(hex: 0x2B272F).color, ColorValue(hex: 0x100E12).color],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .padding(size * 0.14)
                Capsule()
                    .fill(Self.brass)
                    .frame(width: 3, height: size * 0.24)
                    .offset(y: size * (0.07 + 0.12 - 0.5))
                    .rotationEffect(.degrees(HiFiKnobGeometry.angle(for: value)))
            }
        }
    }

    private static let brass = ColorValue(hex: 0xE9CFA3).color

    /// Light running around a lathe-turned rim.
    private static let turnedMetal = AngularGradient(
        stops: [
            (0x2E2A32, 0), (0x8E8794, 0.08), (0x26222A, 0.18), (0x151317, 0.30), (0x6F6875, 0.42),
            (0x1D1A20, 0.52), (0x8E8794, 0.60), (0x26222A, 0.70), (0x151317, 0.82), (0x5B5561, 0.92),
            (0x2E2A32, 1),
        ].map { Gradient.Stop(color: ColorValue(hex: $0.0).color, location: $0.1) },
        center: .center,
        angle: .degrees(-70)
    )
}

#Preview("Knob") {
    @Previewable @State var value = 0.62
    HiFiKnob(value: $value, label: DesignSystemStrings.volumeLabel)
        .padding(40)
        .background { MetalSurface() }
        .preferredColorScheme(.dark)
}
