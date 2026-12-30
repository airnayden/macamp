// GainCurve — the line the ten faders of the equalizer make.
import DesignSystem
import SwiftUI

/// The marks beside the grooves, and the curve through the handles.
struct GainCurve: View {
    let gains: [Double]
    let range: ClosedRange<Double>

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.isOnLitDial) private var isOnLitDial
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let geometry = HiFiGainFaderGeometry(range: range, height: proxy.size.height)
            let shape = GainCurveShape(
                shares: HiFiAnimatedValues(gains.map { Double(geometry.position(of: $0) / proxy.size.height) })
            )
            ZStack {
                marks(geometry)
                if isOnLitDial {
                    shape.line.stroke(DialInk.red, lineWidth: 2.2)
                } else {
                    shape.fill(LinearGradient(
                        colors: [glow.high.color.opacity(0.26), glow.high.color.opacity(0.1)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    shape.line.stroke(tokens.hifi.text.resolve(scheme).opacity(0.7), lineWidth: 1.4)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: gains)
        }
    }

    private func marks(_ geometry: HiFiGainFaderGeometry) -> some View {
        let color = tokens.hifi.veil.resolve(scheme)
        // The dial is ruled from side to side.
        let isRuled = isOnLitDial
        return Canvas { context, size in
            let column = size.width / CGFloat(max(1, gains.count))
            var small = Path()
            var middle = Path()
            if isRuled {
                for gain in stride(from: range.lowerBound, through: range.upperBound, by: 4) {
                    let ends = [0, size.width].map { CGPoint(x: $0, y: geometry.position(of: gain)) }
                    if gain == 0 { middle.addLines(ends) } else { small.addLines(ends) }
                }
            }
            for index in isRuled ? 0 ..< 0 : gains.indices {
                let centre = column * (CGFloat(index) + 0.5)
                for gain in stride(from: range.lowerBound, through: range.upperBound, by: 2) {
                    let height = geometry.position(of: gain)
                    for side in [-1.0, 1.0] {
                        let near = CGPoint(x: centre + side * 10, y: height)
                        let far = CGPoint(x: centre + side * 27, y: height)
                        if gain == 0 { middle.addLines([near, far]) } else { small.addLines([near, far]) }
                    }
                }
            }
            context.stroke(small, with: .color(color.opacity(0.17)), lineWidth: 1)
            context.stroke(middle, with: .color(color.opacity(0.42)), lineWidth: 1)
        }
    }
}

/// Runs level from the edges to the first and last fader, and through the others in between.
private struct GainCurveShape: Shape {
    /// How far down each point is, `0` being the top.
    var shares: HiFiAnimatedValues

    var animatableData: HiFiAnimatedValues {
        get { shares }
        set { shares = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = curve(in: rect)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }

    /// Only the upper edge.
    var line: some Shape {
        GainLineShape(area: self)
    }

    fileprivate func curve(in rect: CGRect) -> Path {
        let column = rect.width / CGFloat(max(1, shares.values.count))
        let points = shares.values.enumerated().map { index, share in
            CGPoint(x: rect.minX + column * (CGFloat(index) + 0.5), y: rect.minY + rect.height * share)
        }
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: CGPoint(x: rect.minX, y: first.y))
        path.addLine(to: first)
        for (from, onward) in zip(points, points.dropFirst()) {
            let middle = (from.x + onward.x) / 2
            path.addCurve(
                to: onward,
                control1: CGPoint(x: middle, y: from.y),
                control2: CGPoint(x: middle, y: onward.y)
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: last.y))
        return path
    }
}

private struct GainLineShape: Shape {
    var area: GainCurveShape

    var animatableData: HiFiAnimatedValues {
        get { area.shares }
        set { area.shares = newValue }
    }

    func path(in rect: CGRect) -> Path {
        area.curve(in: rect)
    }
}

/// Several numbers that move together.
struct HiFiAnimatedValues: VectorArithmetic {
    var values: [Double]

    init(_ values: [Double]) {
        self.values = values
    }

    static var zero: HiFiAnimatedValues {
        HiFiAnimatedValues([])
    }

    static func + (left: HiFiAnimatedValues, right: HiFiAnimatedValues) -> HiFiAnimatedValues {
        joined(left, right, +)
    }

    static func - (left: HiFiAnimatedValues, right: HiFiAnimatedValues) -> HiFiAnimatedValues {
        joined(left, right, -)
    }

    mutating func scale(by factor: Double) {
        values = values.map { $0 * factor }
    }

    var magnitudeSquared: Double {
        values.reduce(0) { $0 + $1 * $1 }
    }

    /// `zero` has no values, so a missing one counts as nought.
    private static func joined(
        _ left: HiFiAnimatedValues,
        _ right: HiFiAnimatedValues,
        _ operation: (Double, Double) -> Double
    ) -> HiFiAnimatedValues {
        let count = max(left.values.count, right.values.count)
        return HiFiAnimatedValues((0 ..< count).map { index in
            operation(
                left.values.indices.contains(index) ? left.values[index] : 0,
                right.values.indices.contains(index) ? right.values[index] : 0
            )
        })
    }
}
