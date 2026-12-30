import SwiftUI

/// The two lamp colours the hi-fi takes from the cover of the playing song.
///
/// `high` lights the play key, the volume and the top of the wave; `low` lights the
/// clock and the foot of the wave. Both are always bright enough to read against black
/// glass and to carry dark lettering, whatever the cover looks like
/// (see ``ThemeExtractor``).
public struct CoverGlow: Sendable, Equatable, Hashable {
    public var high: ColorValue
    public var low: ColorValue

    public init(high: ColorValue, low: ColorValue) {
        self.high = high
        self.low = low
    }

    /// MacAMP's own neon — used with no cover, or with a cover that has no colour.
    public static let macAMP = CoverGlow(high: ColorValue(hex: 0xFF2E88), low: ColorValue(hex: 0xFF9A4D))

    /// `high` as a glyph colour on a metal key.
    public func glyph(for scheme: ColorScheme) -> ColorValue {
        scheme == .dark
            ? high.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.32)
            : high.mixed(with: ColorValue(hex: 0x16060F), amount: 0.54)
            .darkened(untilContrast: 4.5, against: HiFiColors.standard.keyBottom.light)
    }

    /// `high` as the glass of a lit neon tube standing on metal: nearly white by night, deep by day.
    public func tube(for scheme: ColorScheme) -> ColorValue {
        scheme == .dark
            ? high.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.36)
            : high.darkened(untilContrast: 4.5, against: HiFiColors.standard.metalMiddle.light)
    }

    /// `low` as the clock's colour on the glass.
    public var clock: ColorValue {
        low.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.24)
    }
}

public extension EnvironmentValues {
    @Entry var coverGlow: CoverGlow = .macAMP
}

public extension View {
    /// Lights a subtree with the given cover colours.
    func coverGlow(_ glow: CoverGlow) -> some View {
        environment(\.coverGlow, glow)
    }
}

public extension ColorValue {
    /// A straight sRGB blend; `amount` 0 is this colour, 1 is `other`.
    func mixed(with other: ColorValue, amount: Double) -> ColorValue {
        let share = amount.clampedUnit
        return ColorValue(
            red: red + (other.red - red) * share,
            green: green + (other.green - green) * share,
            blue: blue + (other.blue - blue) * share,
            opacity: opacity + (other.opacity - opacity) * share
        )
    }

    /// WCAG contrast ratio between two opaque colours, always ≥ 1.
    func contrast(against other: ColorValue) -> Double {
        (max(luminance, other.luminance) + 0.05) / (min(luminance, other.luminance) + 0.05)
    }

    /// Blends towards white just far enough to reach `target` relative luminance.
    func lifted(toLuminance target: Double) -> ColorValue {
        stepped(towards: ColorValue(hex: 0xFFFFFF)) { $0.luminance >= target }
    }

    /// Blends towards black just far enough to reach `target` contrast on `background`.
    func darkened(untilContrast target: Double, against background: ColorValue) -> ColorValue {
        stepped(towards: ColorValue(hex: 0x000000)) { $0.contrast(against: background) >= target }
    }

    private func stepped(towards end: ColorValue, until done: (ColorValue) -> Bool) -> ColorValue {
        let steps = 20
        for step in 0 ... steps {
            let candidate = mixed(with: end, amount: Double(step) / Double(steps))
            if done(candidate) { return candidate }
        }
        return end
    }
}
