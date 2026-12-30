// EqualizerBoard — the ten faders, the curve they make, and the keys that set them all.
//
// It holds no equalizer logic: a fader writes through `EQViewModel.setBandGain(_:dB:)`, a key
// applies a preset, and both move the gains the faders and the curve are drawn from. The
// preamp is shown only: it comes with the preset.
import AudioEngine
import DesignSystem
import SwiftUI

struct EqualizerBoard: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var showsHeadphones = false

    var body: some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    title.fixedSize()
                    Spacer(minLength: 20)
                    PresetKeys(offered: 4)
                    headphoneKey
                }
                HStack(spacing: 8) {
                    title.fixedSize()
                    Spacer(minLength: 20)
                    PresetKeys(offered: 0)
                    headphoneKey
                }
            }
            if tokens.look == .tube {
                FaderBoard()
                    .padding(.vertical, 14)
                    .litDial(true, cornerRadius: 9)
                    .padding(.horizontal, 3)
            } else {
                FaderBoard()
            }
        }
        .task { environment.equalizer.loadPresets() }
        .sheet(isPresented: $showsHeadphones) { HeadphoneSheet(model: environment.parametricEqualizer) }
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(MacAMPStrings.playerEqualizer)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            if environment.equalizer.preamp != 0 {
                HStack(spacing: 5) {
                    Text(MacAMPStrings.eqPreamp)
                    Text(verbatim: preamp).monospacedDigit()
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var preamp: String {
        let value = Double(environment.equalizer.preamp)
        return value.formatted(.number.precision(.fractionLength(0 ... 1)).sign(strategy: .always())) + " dB"
    }

    /// Lit while the filters for headphones are in the path.
    private var headphoneKey: some View {
        Button { showsHeadphones = true } label: {
            LampWords(
                text: Text(SoundStrings.headphones),
                isLit: environment.parametricEqualizer.isParametricActive
            )
        }
        .buttonStyle(HiFiKeyStyle(height: 32))
        .fixedSize()
        .pointingHandCursor()
        .accessibilityIdentifier("sound.headphones")
    }
}

/// The ten faders with their gains above and their bands below.
private struct FaderBoard: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let range = -12.0 ... 12.0
    private static let faderHeight: CGFloat = 204

    var body: some View {
        VStack(spacing: 8) {
            row { index, _ in
                Text(verbatim: HiFiGainFader.written(gain(index)))
                    .font(tokens.display(14, bold: true))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
            }
            row { index, band in
                HiFiGainFader(
                    gain: Binding(
                        get: { gain(index) },
                        set: { environment.equalizer.setBandGain(index, dB: Float($0)) }
                    ),
                    in: Self.range,
                    label: Text(verbatim: "\(String(localized: MacAMPStrings.eqBandGain)) \(band.name)")
                )
                .accessibilityIdentifier("sound.fader.\(band.name)")
            }
            .frame(height: Self.faderHeight)
            .background {
                GainCurve(gains: environment.equalizer.bandGains.map(Double.init), range: Self.range)
                    .accessibilityHidden(true)
            }
            row { _, band in
                Text(verbatim: band.name)
                    .font(tokens.display(13))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
    }

    private func row(@ViewBuilder cell: @escaping (Int, EQBand) -> some View) -> some View {
        HStack(spacing: 0) {
            ForEach(EQBand.allCases, id: \.rawValue) { band in
                cell(band.rawValue, band).frame(maxWidth: .infinity)
            }
        }
    }

    private func gain(_ index: Int) -> Double {
        let gains = environment.equalizer.bandGains
        return gains.indices.contains(index) ? Double(gains[index]) : 0
    }
}

private extension EQBand {
    /// Its frequency, short: `32`, `1k`, `16k`.
    var name: String {
        centerFrequency >= 1000 ? "\(Int(centerFrequency / 1000))k" : "\(Int(centerFrequency))"
    }
}

// MARK: - Presets

/// The presets asked for most as keys, the others and the saved ones in a menu.
private struct PresetKeys: View {
    /// How many of them get a key. The menu shows all when there are none.
    let offered: Int

    @Environment(AppEnvironment.self) private var environment

    private static let first = ["Flat", "Rock", "Bass Boost", "Vocal"]

    var body: some View {
        let model = environment.equalizer
        let names = model.presets.map(\.name)
        let keys = Self.first.prefix(offered).filter(names.contains)
        let others = names.filter { !keys.contains($0) }
        ForEach(keys, id: \.self) { name in
            Button { model.applyPreset(named: name) } label: {
                LampWords(text: Text(verbatim: name), isLit: model.selectedPresetName == name)
            }
            .buttonStyle(HiFiKeyStyle(height: 32))
            .fixedSize()
            .pointingHandCursor()
            .accessibilityAddTraits(model.selectedPresetName == name ? .isSelected : [])
            .accessibilityIdentifier("sound.preset.\(name)")
        }
        Menu {
            ForEach(others, id: \.self) { name in
                Toggle(isOn: Binding(
                    get: { model.selectedPresetName == name },
                    set: { _ in model.applyPreset(named: name) }
                )) { Text(verbatim: name) }
            }
        } label: {
            let chosen = model.selectedPresetName.flatMap { others.contains($0) ? $0 : nil }
            LampWords(text: menuName(chosen), isLit: chosen != nil, opensMenu: true)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiKeyStyle(height: 32))
        .fixedSize()
        .pointingHandCursor()
        .accessibilityLabel(Text(MacAMPStrings.eqPreset))
        .accessibilityIdentifier("sound.presets")
    }

    private func menuName(_ chosen: String?) -> Text {
        if let chosen { return Text(verbatim: chosen) }
        return Text(offered == 0 ? MacAMPStrings.eqCustom : SoundStrings.morePresets)
    }
}

// MARK: - Curve

/// The marks beside the grooves, and the curve through the handles.
private struct GainCurve: View {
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
