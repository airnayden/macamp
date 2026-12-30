import SwiftUI

/// The arithmetic of an upright fader for a gain, kept off the view so it can be tested
/// directly and so that a curve can be drawn through the handles.
public struct HiFiGainFaderGeometry: Sendable {
    public static let handle = CGSize(width: 30, height: 14)

    public let range: ClosedRange<Double>
    public let height: CGFloat

    public init(range: ClosedRange<Double>, height: CGFloat) {
        self.range = range
        self.height = height
    }

    /// Where the middle of the handle stands, from the top.
    public func position(of gain: Double) -> CGFloat {
        Self.handle.height / 2 + (height - Self.handle.height) * (1 - HiFiFaderGeometry.share(of: gain, in: range))
    }

    /// The gain under the pointer, in whole decibels.
    public func gain(at position: CGFloat) -> Double {
        let travel = max(1, height - Self.handle.height)
        let share = (1 - Double((position - Self.handle.height / 2) / travel)).clampedUnit
        return (range.lowerBound + share * (range.upperBound - range.lowerBound)).rounded()
    }
}

/// An upright fader for one band of an equalizer: a black groove, lit from the middle to a
/// metal handle.
public struct HiFiGainFader: View {
    @Binding private var gain: Double
    private let range: ClosedRange<Double>
    private let label: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isDragging = false

    public init(gain: Binding<Double>, in range: ClosedRange<Double>, label: Text) {
        _gain = gain
        self.range = range
        self.label = label
    }

    public var body: some View {
        GeometryReader { proxy in
            let geometry = HiFiGainFaderGeometry(range: range, height: proxy.size.height)
            let position = geometry.position(of: gain)
            let middle = geometry.position(of: 0)
            ZStack(alignment: .top) {
                groove
                if tokens.look == .neon {
                    Capsule()
                        .fill(glow.high.color)
                        .shadow(color: glow.high.color.opacity(0.6), radius: 4)
                        .frame(width: 3, height: abs(position - middle))
                        .offset(y: min(position, middle))
                }
                FaderHandle(size: HiFiGainFaderGeometry.handle, mark: .horizontal)
                    .offset(y: position - HiFiGainFaderGeometry.handle.height / 2)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .animation(isDragging || reduceMotion ? nil : .easeOut(duration: 0.25), value: gain)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        gain = geometry.gain(at: gesture.location.y)
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: "\(Self.written(gain)) dB"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: gain = min(range.upperBound, gain + 1)
            case .decrement: gain = max(range.lowerBound, gain - 1)
            @unknown default: break
            }
        }
    }

    private var groove: some View {
        Capsule()
            .fill(tokens.hifi.glass.color.shadow(.inner(color: .black, radius: 2, y: 1)))
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [.black, .white.opacity(scheme == .dark ? 0.14 : 0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            }
            .frame(width: 9)
    }

    /// Whole decibels, with a sign unless it is none.
    public static func written(_ gain: Double) -> String {
        let whole = Int(gain.rounded())
        return whole > 0 ? "+\(whole)" : "\(whole)"
    }
}

#Preview("Gain faders") {
    @Previewable @State var gains = [5.0, 4, 2, -1, -2, 0]
    HStack {
        ForEach(gains.indices, id: \.self) { index in
            HiFiGainFader(gain: $gains[index], in: -12 ... 12, label: Text(DesignSystemStrings.volumeLabel))
        }
    }
    .frame(width: 420, height: 190)
    .padding(40)
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
