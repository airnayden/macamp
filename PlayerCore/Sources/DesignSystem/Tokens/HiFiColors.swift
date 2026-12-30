import SwiftUI

/// The materials of the hi-fi look: brushed metal, square keys, black glass and
/// the champagne lettering on them.
///
/// Dark appearance is black metal, light appearance is silver. The glass is black
/// in both, exactly like the display of a real receiver, so everything drawn ON
/// the glass uses the dark variants regardless of the scheme (see ``SwiftUI/View/onGlass()``).
///
/// These sit beside ``ColorPalette`` rather than inside it: the palette holds the
/// plain roles any skin has, these the materials of the hi-fi.
public struct HiFiColors: Sendable, Equatable {
    /// Metal gradient, top / middle / bottom.
    public var metalTop: AdaptiveColor
    public var metalMiddle: AdaptiveColor
    public var metalBottom: AdaptiveColor
    /// The fine vertical grain brushed into the metal.
    public var grain: AdaptiveColor
    /// The bright line where a metal panel catches the light.
    public var edge: AdaptiveColor
    public var sheen: AdaptiveColor

    public var text: AdaptiveColor
    public var textSoft: AdaptiveColor
    /// Printed lettering and small marks.
    public var gold: AdaptiveColor

    public var keyTop: AdaptiveColor
    public var keyBottom: AdaptiveColor
    public var keyHoverTop: AdaptiveColor
    public var keyHoverBottom: AdaptiveColor
    public var keyEdge: AdaptiveColor
    public var keyBorder: AdaptiveColor
    public var keyShadow: AdaptiveColor

    /// Black glass and its rim.
    public var glass: ColorValue
    public var glassBorder: ColorValue
    public var glassLip: ColorValue
    /// Unlit cells and unlit lamps on the glass.
    public var cellOff: ColorValue
    public var lampOff: ColorValue
    public var lampRing: ColorValue
    /// A lamp that says "ready", as opposed to one lit in the cover's colour for "on".
    public var lampReady: ColorValue
    /// Ruler lines under the song's wave.
    public var ruler: ColorValue
    public var playhead: ColorValue
    /// Glyphs printed on a lit key.
    public var liveInk: ColorValue
    /// Unlit marks printed beside a fader.
    public var faderMark: AdaptiveColor

    /// What lies under the artwork, and what shades it behind words.
    public var stage: AdaptiveColor
    /// The see-through panels in front of the artwork: sidebar, controls, side panel.
    public var panel: AdaptiveColor
    /// Hover, selection and outlines, always at a low opacity over the artwork.
    public var veil: AdaptiveColor
    /// Names in the sidebar, between ``text`` and ``textSoft``.
    public var label: AdaptiveColor
    /// The row or box the listener picked.
    public var pick: AdaptiveColor
    /// The one filled button of a screen, resting and hovered, and the lettering on it.
    public var primary: AdaptiveColor
    public var primaryHover: AdaptiveColor
    public var onPrimary: AdaptiveColor
    /// The groove a row of choices sits in, and the raised one that is switched on.
    public var groove: AdaptiveColor
    public var choiceTop: AdaptiveColor
    public var choiceBottom: AdaptiveColor
    /// Lyrics that are not being sung right now.
    public var quietWords: AdaptiveColor
}

public extension HiFiColors {
    static let standard = HiFiColors(
        metalTop: AdaptiveColor(light: ColorValue(hex: 0xF7F4F0), dark: ColorValue(hex: 0x29252D)),
        metalMiddle: AdaptiveColor(light: ColorValue(hex: 0xDDD8D1), dark: ColorValue(hex: 0x131116)),
        metalBottom: AdaptiveColor(light: ColorValue(hex: 0xC6C0B8), dark: ColorValue(hex: 0x0A090C)),
        grain: AdaptiveColor(
            light: ColorValue(hex: 0xFFFFFF, opacity: 0.34),
            dark: ColorValue(hex: 0xFFFFFF, opacity: 0.02)
        ),
        edge: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0xE9CFA3, opacity: 0.6)),
        sheen: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0xFFFFFF, opacity: 0.07)),
        text: AdaptiveColor(light: ColorValue(hex: 0x22132B), dark: ColorValue(hex: 0xF7F1FA)),
        textSoft: AdaptiveColor(light: ColorValue(hex: 0x4F3E5A), dark: ColorValue(hex: 0xCBBEDB)),
        gold: AdaptiveColor(light: ColorValue(hex: 0x5E3F08), dark: ColorValue(hex: 0xE9CFA3)),
        keyTop: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0x322E36)),
        keyBottom: AdaptiveColor(light: ColorValue(hex: 0xD3CDC5), dark: ColorValue(hex: 0x161418)),
        keyHoverTop: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0x3E3943)),
        keyHoverBottom: AdaptiveColor(light: ColorValue(hex: 0xE4DFD8), dark: ColorValue(hex: 0x1C1A1F)),
        keyEdge: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0x625A66)),
        keyBorder: AdaptiveColor(light: ColorValue(hex: 0x8D8580), dark: ColorValue(hex: 0x020203)),
        keyShadow: AdaptiveColor(
            light: ColorValue(hex: 0x3C283C, opacity: 0.32),
            dark: ColorValue(hex: 0x000000, opacity: 0.7)
        ),
        glass: ColorValue(hex: 0x08040E),
        glassBorder: ColorValue(hex: 0x050109),
        glassLip: ColorValue(hex: 0x4A434F),
        cellOff: ColorValue(hex: 0x46385A),
        lampOff: ColorValue(hex: 0x0A090B),
        lampRing: ColorValue(hex: 0x5E5663),
        lampReady: ColorValue(hex: 0xFFB648),
        ruler: ColorValue(hex: 0xA6936F),
        playhead: ColorValue(hex: 0xFFF3E2),
        liveInk: ColorValue(hex: 0x14070F),
        faderMark: AdaptiveColor(light: ColorValue(hex: 0x6F6672), dark: ColorValue(hex: 0x4D4652)),
        stage: AdaptiveColor(light: ColorValue(hex: 0xFCF3EF), dark: ColorValue(hex: 0x07040B)),
        panel: AdaptiveColor(light: ColorValue(hex: 0xFDF8F5), dark: ColorValue(hex: 0x08040E)),
        veil: AdaptiveColor(light: ColorValue(hex: 0x2C1438), dark: ColorValue(hex: 0xFFFFFF)),
        label: AdaptiveColor(light: ColorValue(hex: 0x3B2A45), dark: ColorValue(hex: 0xDDD2E8)),
        pick: AdaptiveColor(light: ColorValue(hex: 0x74500F), dark: ColorValue(hex: 0xE9CFA3)),
        primary: AdaptiveColor(light: ColorValue(hex: 0x1D1422), dark: ColorValue(hex: 0xE9CFA3)),
        primaryHover: AdaptiveColor(light: ColorValue(hex: 0x3A2C42), dark: ColorValue(hex: 0xF6E2BF)),
        onPrimary: AdaptiveColor(light: ColorValue(hex: 0xF8EBD3), dark: ColorValue(hex: 0x1C1206)),
        groove: AdaptiveColor(light: ColorValue(hex: 0xD9D2CB), dark: ColorValue(hex: 0x08040E)),
        choiceTop: AdaptiveColor(light: ColorValue(hex: 0xFFFFFF), dark: ColorValue(hex: 0x423C47)),
        choiceBottom: AdaptiveColor(light: ColorValue(hex: 0xEDE8E2), dark: ColorValue(hex: 0x242028)),
        quietWords: AdaptiveColor(light: ColorValue(hex: 0x6B5A77), dark: ColorValue(hex: 0xA999BC))
    )
}
