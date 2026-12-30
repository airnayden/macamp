import SwiftUI

// The colours of the tube look: dark warm metal, brass and lamp light. It is always dark, so
// light and dark appearance have the same ones.

public extension HiFiColors {
    static let tube = HiFiColors(
        metalTop: AdaptiveColor(ColorValue(hex: 0x2C211A)),
        metalMiddle: AdaptiveColor(ColorValue(hex: 0x18110C)),
        metalBottom: AdaptiveColor(ColorValue(hex: 0x0D0806)),
        grain: AdaptiveColor(ColorValue(hex: 0xFFFFFF, opacity: 0.025)),
        edge: AdaptiveColor(ColorValue(hex: 0xD9B679, opacity: 0.75)),
        sheen: AdaptiveColor(ColorValue(hex: 0xFFFFFF, opacity: 0.06)),
        text: AdaptiveColor(ColorValue(hex: 0xFFF1DA)),
        textSoft: AdaptiveColor(ColorValue(hex: 0xD9BD98)),
        gold: AdaptiveColor(ColorValue(hex: 0xE9C88E)),
        keyTop: AdaptiveColor(ColorValue(hex: 0x3A2C22)),
        keyBottom: AdaptiveColor(ColorValue(hex: 0x1A110B)),
        keyHoverTop: AdaptiveColor(ColorValue(hex: 0x4A392C)),
        keyHoverBottom: AdaptiveColor(ColorValue(hex: 0x24180F)),
        keyEdge: AdaptiveColor(ColorValue(hex: 0x7A6146)),
        keyBorder: AdaptiveColor(ColorValue(hex: 0x050302)),
        keyShadow: AdaptiveColor(ColorValue(hex: 0x000000, opacity: 0.7)),
        glass: ColorValue(hex: 0x0D0704),
        glassBorder: ColorValue(hex: 0x060302),
        glassLip: ColorValue(hex: 0x6E5631),
        cellOff: ColorValue(hex: 0x4A3524),
        lampOff: ColorValue(hex: 0x140B06),
        lampRing: ColorValue(hex: 0x8E7043),
        lampReady: ColorValue(hex: 0xFFB648),
        ruler: ColorValue(hex: 0xA6895F),
        playhead: ColorValue(hex: 0xFFF1DA),
        liveInk: ColorValue(hex: 0x2A1606),
        faderMark: AdaptiveColor(ColorValue(hex: 0x5C4A38)),
        stage: AdaptiveColor(ColorValue(hex: 0x090504)),
        panel: AdaptiveColor(ColorValue(hex: 0x0F0805)),
        veil: AdaptiveColor(ColorValue(hex: 0xFFE9C8)),
        label: AdaptiveColor(ColorValue(hex: 0xEBD5B4)),
        pick: AdaptiveColor(ColorValue(hex: 0xF6CF8B)),
        primary: AdaptiveColor(ColorValue(hex: 0xF2DBAE)),
        primaryHover: AdaptiveColor(ColorValue(hex: 0xFFEFCF)),
        onPrimary: AdaptiveColor(ColorValue(hex: 0x2A1606)),
        groove: AdaptiveColor(ColorValue(hex: 0x0A0503)),
        choiceTop: AdaptiveColor(ColorValue(hex: 0x4A392C)),
        choiceBottom: AdaptiveColor(ColorValue(hex: 0x261A12)),
        quietWords: AdaptiveColor(ColorValue(hex: 0xB59A78))
    )
}

public extension DesignTokens {
    /// The same look for what stands on a lit dial: everything printed on it is dark.
    var onDial: DesignTokens {
        var tokens = self
        let strong = AdaptiveColor(ColorValue(hex: 0x2A1606))
        let soft = AdaptiveColor(ColorValue(hex: 0x6B3410))
        tokens.hifi.text = strong
        tokens.hifi.label = strong
        tokens.hifi.textSoft = soft
        tokens.hifi.gold = soft
        tokens.hifi.veil = strong
        tokens.hifi.onPrimary = AdaptiveColor(ColorValue(hex: 0xFFF0CB))
        tokens.colors.textPrimary = strong
        tokens.colors.textSecondary = soft
        tokens.colors.textTertiary = soft
        tokens.colors.accent = soft
        return tokens
    }

    /// The name of the song that is playing, in a list.
    func playingInk(_ scheme: ColorScheme) -> Color {
        (look == .tube ? CoverGlow.wire.low : CoverGlow.macAMP.glyph(for: scheme)).color
    }
}

public extension ColorPalette {
    static let tube: ColorPalette = {
        var palette = ColorPalette.withAccent(dark: ColorValue(hex: 0xE9C88E), light: ColorValue(hex: 0xE9C88E))
        palette.canvas = AdaptiveColor(ColorValue(hex: 0x090504))
        palette.surface = AdaptiveColor(ColorValue(hex: 0x18110C))
        palette.surfaceRaised = AdaptiveColor(ColorValue(hex: 0x2C211A))
        palette.textPrimary = AdaptiveColor(ColorValue(hex: 0xFFF1DA))
        palette.textSecondary = AdaptiveColor(ColorValue(hex: 0xD9BD98))
        palette.textTertiary = AdaptiveColor(ColorValue(hex: 0xB59A78))
        palette.separator = AdaptiveColor(ColorValue(hex: 0xFFE9C8, opacity: 0.12))
        palette.onAccent = AdaptiveColor(ColorValue(hex: 0x2A1606))
        return palette
    }()
}

public extension CoverGlow {
    /// The light of a heated wire. The tube look does not take its light from the cover.
    static let wire = CoverGlow(high: ColorValue(hex: 0xFF9A3D), low: ColorValue(hex: 0xFFC46B))
}

public extension DesignTokens {
    static let tube: DesignTokens = {
        var tokens = DesignTokens.standard
        tokens.colors = .tube
        tokens.hifi = .tube
        tokens.look = .tube
        return tokens
    }()
}
