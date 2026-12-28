import Foundation

/// Picks the two lamp colours of a ``CoverGlow`` out of a cover's colour tally.
///
/// ``ExtractedPalette/accent`` answers "what colour is this cover mostly", which is
/// often a dull brown or grey. A lamp needs the cover's most ALIVE colours instead, so
/// this looks only at saturated, bright-enough pixels, groups them by hue, takes the
/// strongest group and then the strongest one clearly different from it.
extension ThemeExtractor {
    private struct HueGroup {
        var weight = 0.0
        var red = 0.0
        var green = 0.0
        var blue = 0.0

        mutating func add(_ color: ColorValue, weight extra: Double) {
            weight += extra
            red += color.red * extra
            green += color.green * extra
            blue += color.blue * extra
        }
    }

    private static let hueGroups = 24
    /// Two colours count as different from three groups (45°) apart.
    private static let minimumHueDistance = 3
    /// Below this share of colourful pixels a cover counts as black and white.
    private static let minimumColourfulShare = 0.02
    /// The second colour must carry at least this much of the first one's weight.
    private static let minimumSecondWeight = 0.07

    static func glow(from colours: [(color: ColorValue, count: Int)], samples: Int) -> CoverGlow {
        guard samples > 0 else { return .macAMP }
        var groups = [HueGroup](repeating: HueGroup(), count: hueGroups)
        var colourful = 0
        for (color, count) in colours {
            let vividness = saturation(color)
            let light = brightness(color)
            guard vividness >= 0.28, light >= 0.22 else { continue }
            colourful += count
            let index = Int(hue(color) * Double(hueGroups)) % hueGroups
            groups[index].add(color, weight: Double(count) * pow(vividness, 1.5) * light)
        }
        guard Double(colourful) / Double(samples) >= minimumColourfulShare else { return .macAMP }

        let weights = groups.indices.map { index in
            groups[index].weight + 0.5 * (neighbour(groups, index, -1).weight + neighbour(groups, index, 1).weight)
        }
        guard let first = weights.indices.max(by: { weights[$0] < weights[$1] }) else { return .macAMP }
        let high = lampColour(average(groups, around: first))

        let second = weights.indices
            .filter { hueDistance($0, first) >= minimumHueDistance }
            .max { weights[$0] < weights[$1] }
        if let second, weights[second] >= weights[first] * minimumSecondWeight {
            return CoverGlow(high: high, low: lampColour(average(groups, around: second)))
        }
        // A one-colour cover: the same hue, paler, like a lamp behind frosted glass.
        return CoverGlow(high: high, low: high.mixed(with: ColorValue(hex: 0xFFF1DC), amount: 0.5))
    }

    /// Turns a printed colour into a light: full brightness, saturated but not neon, and
    /// never darker than what stays readable on black glass and under dark lettering.
    static func lampColour(_ color: ColorValue) -> ColorValue {
        let high = max(color.red, color.green, color.blue)
        guard high > 0 else { return CoverGlow.macAMP.high }
        let target = min(max(saturation(color), 0.42), 0.84)
        let current = max(saturation(color), 0.001)
        func channel(_ value: Double) -> Double {
            (1 - (1 - value / high) * target / current).clampedUnit
        }
        return ColorValue(red: channel(color.red), green: channel(color.green), blue: channel(color.blue))
            .lifted(toLuminance: 0.27)
    }

    // MARK: Hue helpers

    /// Hue as a fraction of the colour wheel, `0 ..< 1`.
    static func hue(_ color: ColorValue) -> Double {
        let high = max(color.red, color.green, color.blue)
        let span = high - min(color.red, color.green, color.blue)
        guard span > 0 else { return 0 }
        let sixth: Double = if high == color.red {
            (color.green - color.blue) / span
        } else if high == color.green {
            (color.blue - color.red) / span + 2
        } else {
            (color.red - color.green) / span + 4
        }
        let turn = sixth / 6
        return turn < 0 ? turn + 1 : turn
    }

    private static func neighbour(_ groups: [HueGroup], _ index: Int, _ offset: Int) -> HueGroup {
        groups[(index + offset + hueGroups) % hueGroups]
    }

    private static func hueDistance(_ lhs: Int, _ rhs: Int) -> Int {
        let direct = abs(lhs - rhs)
        return min(direct, hueGroups - direct)
    }

    private static func average(_ groups: [HueGroup], around index: Int) -> ColorValue {
        let near = [neighbour(groups, index, -1), groups[index], neighbour(groups, index, 1)]
        let total = near.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return CoverGlow.macAMP.high }
        return ColorValue(
            red: near.reduce(0) { $0 + $1.red } / total,
            green: near.reduce(0) { $0 + $1.green } / total,
            blue: near.reduce(0) { $0 + $1.blue } / total
        )
    }
}
