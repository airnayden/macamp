import SwiftUI

/// The arithmetic of a sliding fader, kept off the view so it can be tested directly.
public enum HiFiFaderGeometry {
    public static let handle = CGSize(width: 18, height: 26)

    /// Where the middle of the handle stands on a track of `length`.
    public static func position(of value: Double, in range: ClosedRange<Double>, length: CGFloat) -> CGFloat {
        handle.width / 2 + (length - handle.width) * share(of: value, in: range)
    }

    /// The value under the pointer, snapped to `step` when there is one.
    public static func value(
        at position: CGFloat, in range: ClosedRange<Double>, step: Double?, length: CGFloat
    ) -> Double {
        let share = Double((position - handle.width / 2) / max(1, length - handle.width)).clampedUnit
        let raw = range.lowerBound + share * (range.upperBound - range.lowerBound)
        guard let step, step > 0 else { return raw }
        let snapped = range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step
        return min(range.upperBound, max(range.lowerBound, snapped))
    }

    static func share(of value: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        return span > 0 ? ((value - range.lowerBound) / span).clampedUnit : 0
    }

    /// How far from the middle of the handle the pointer took hold of it, so that the handle
    /// does not jump under it. Beside the handle it is nothing: there the handle comes along.
    public static func hold(at position: CGFloat, handleAt middle: CGFloat) -> CGFloat {
        abs(position - middle) <= handle.width / 2 + 2 ? position - middle : 0
    }

    /// Lets a fader whose rest is in the middle fall into it from close by.
    public static func settled(_ value: Double, in range: ClosedRange<Double>) -> Double {
        abs(share(of: value, in: range) - 0.5) < 0.03 ? (range.lowerBound + range.upperBound) / 2 : value
    }
}

/// A fader lying on its side: a groove filled up to a metal handle.
///
/// Click anywhere on it, or drag the handle.
public struct HiFiFader: View {
    /// What it is filled with.
    public enum Light: Sendable {
        /// Gold, for a setting.
        case gold
        /// The cover's colour and a printed scale, for what is turned while listening.
        case cover
        /// The cover's colour on a thin line, with a small round handle: the volume.
        case line
    }

    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double?
    private let light: Light
    private let restsInMiddle: Bool
    private let label: LocalizedStringResource
    private let valueText: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.isEnabled) private var isEnabled

    /// Where on the handle the pointer holds it, for as long as it does.
    @State private var hold: CGFloat?

    /// How far a finger or the pointer goes before the handle follows. A finger that comes down
    /// here may want to scroll the page the fader stands on.
    private static var start: CGFloat {
        #if os(iOS)
            12
        #else
            0
        #endif
    }

    /// - Parameters:
    ///   - restsInMiddle: fills it from the middle, where the handle clicks into place.
    ///   - label: names it for VoiceOver; not shown.
    ///   - valueText: what VoiceOver reads as its value.
    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double> = 0 ... 1,
        step: Double? = nil,
        light: Light = .gold,
        restsInMiddle: Bool = false,
        label: LocalizedStringResource,
        valueText: Text
    ) {
        _value = value
        self.range = range
        self.step = step
        self.light = light
        self.restsInMiddle = restsInMiddle
        self.label = label
        self.valueText = valueText
    }

    public var body: some View {
        GeometryReader { proxy in
            let length = proxy.size.width
            let position = HiFiFaderGeometry.position(of: value, in: range, length: length)
            ZStack(alignment: .leading) {
                groove(filledTo: position, length: length)
                handle
                    .offset(x: position - HiFiFaderGeometry.handle.width / 2)
            }
            .frame(height: proxy.size.height)
            .background {
                if light == .cover {
                    FaderScale(lit: lit, tint: glow.high.color, ink: tokens.hifi.faderMark.resolve(scheme))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: Self.start)
                    .onChanged { gesture in
                        let start = gesture.startLocation.x
                        let held = hold ?? HiFiFaderGeometry.hold(at: start, handleAt: position)
                        if hold == nil { hold = held }
                        let pointed = HiFiFaderGeometry.value(
                            at: gesture.location.x - held, in: range, step: step, length: length
                        )
                        value = restsInMiddle ? HiFiFaderGeometry.settled(pointed, in: range) : pointed
                    }
                    .onEnded { _ in hold = nil }
            )
        }
        .frame(height: light == .cover ? 38 : 28)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            let nudge = step ?? (range.upperBound - range.lowerBound) / 20
            switch direction {
            case .increment: value = min(range.upperBound, value + nudge)
            case .decrement: value = max(range.lowerBound, value - nudge)
            @unknown default: break
            }
        }
    }

    /// Which part of the way is lit, from 0 at its beginning to 1.
    private var lit: ClosedRange<Double> {
        let share = HiFiFaderGeometry.share(of: value, in: range)
        return restsInMiddle ? min(share, 0.5) ... max(share, 0.5) : 0 ... share
    }

    @ViewBuilder
    private var handle: some View {
        if light == .line, tokens.look == .neon {
            Circle()
                .fill(ColorValue(hex: 0xFFFAF2).color)
                .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: 2.5, y: 1)
                .frame(width: 16, height: 16)
                .frame(width: HiFiFaderGeometry.handle.width)
        } else {
            FaderHandle(size: HiFiFaderGeometry.handle, mark: .vertical)
        }
    }

    private func groove(filledTo position: CGFloat, length: CGFloat) -> some View {
        let from = restsInMiddle ? min(position, length / 2) : 0
        let upTo = restsInMiddle ? max(position, length / 2) : max(6, position)
        return Capsule()
            .fill(light == .line && scheme == .light ? tokens.hifi.keyBorder.light.color : tokens.hifi.glass.color)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(light == .gold ? tokens.hifi.gold.dark.color : glow.high.color)
                    .frame(width: upTo - from)
                    .offset(x: from)
            }
            .frame(height: light == .line ? 3 : 6)
            .padding(1)
            .background(light == .line && scheme == .light ? .clear : .black, in: Capsule())
            .background { Capsule().fill(.white.opacity(scheme == .dark ? 0.12 : 0.7)).offset(y: 1) }
    }
}

/// The marks printed above and below a fader's groove, lit as far as it is filled.
private struct FaderScale: View {
    let lit: ClosedRange<Double>
    let tint: Color
    let ink: Color

    private static let steps = 10

    var body: some View {
        Canvas { context, size in
            let handle = HiFiFaderGeometry.handle.width
            for index in 0 ... Self.steps {
                let share = Double(index) / Double(Self.steps)
                let left = handle / 2 + (size.width - handle) * share
                let length: CGFloat = index % 5 == 0 ? 7 : 4
                var mark = Path()
                mark.addRect(CGRect(x: left - 0.75, y: 0, width: 1.5, height: length))
                mark.addRect(CGRect(x: left - 0.75, y: size.height - length, width: 1.5, height: length))
                let isLit = lit.contains(share) && lit.lowerBound < lit.upperBound
                context.fill(mark, with: .color(isLit ? tint : ink))
            }
        }
        .allowsHitTesting(false)
    }
}

/// The metal handle of a fader, with a gold line across it.
public struct FaderHandle: View {
    public enum Mark: Sendable { case horizontal, vertical }

    private let size: CGSize
    private let mark: Mark

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    public init(size: CGSize, mark: Mark) {
        self.size = size
        self.mark = mark
    }

    public var body: some View {
        if tokens.look == .tube { brass } else { blackMetal }
    }

    /// Turned out of one piece, with a dark line cut across it.
    private var brass: some View {
        let isUpright = mark == .vertical
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(LinearGradient(
                stops: [
                    Gradient.Stop(color: Brass.dark.color, location: 0),
                    Gradient.Stop(color: Brass.light.color, location: 0.2),
                    Gradient.Stop(color: ColorValue(hex: 0xD9BC88).color, location: 0.42),
                    Gradient.Stop(color: ColorValue(hex: 0x3A2410).color, location: 0.46),
                    Gradient.Stop(color: ColorValue(hex: 0x3A2410).color, location: 0.54),
                    Gradient.Stop(color: ColorValue(hex: 0xD9BC88).color, location: 0.58),
                    Gradient.Stop(color: Brass.dark.color, location: 1),
                ],
                startPoint: isUpright ? .leading : .top,
                endPoint: isUpright ? .trailing : .bottom
            ))
            .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
            .frame(width: size.width, height: size.height)
            .accessibilityHidden(true)
    }

    /// Black metal in both appearances, like the glass.
    private var blackMetal: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return shape
            .fill(LinearGradient(
                colors: [ColorValue(hex: 0x6F6875).color, ColorValue(hex: 0x26222A).color],
                startPoint: .top,
                endPoint: .bottom
            ))
            .overlay {
                tokens.hifi.gold.dark.color
                    .frame(width: mark == .vertical ? 2 : nil, height: mark == .horizontal ? 2 : nil)
                    .padding(.vertical, mark == .vertical ? 1 : 0)
                    .padding(.horizontal, mark == .horizontal ? 3 : 0)
            }
            .overlay { shape.strokeBorder(tokens.hifi.keyBorder.dark.color, lineWidth: 1) }
            .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: 3, y: 2)
            .frame(width: size.width, height: size.height)
            .accessibilityHidden(true)
    }
}

#Preview("Fader") {
    @Previewable @State var value = 0.7
    let text = Text(value, format: .percent)
    VStack(spacing: 30) {
        HiFiFader(value: $value, label: DesignSystemStrings.volumeLabel, valueText: text)
        HiFiFader(value: $value, light: .cover, label: DesignSystemStrings.volumeLabel, valueText: text)
        HiFiFader(value: $value, light: .line, label: DesignSystemStrings.volumeLabel, valueText: text)
        HiFiFader(
            value: $value, light: .cover, restsInMiddle: true, label: DesignSystemStrings.balanceLabel, valueText: text
        )
    }
    .frame(width: 320)
    .padding(40)
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
