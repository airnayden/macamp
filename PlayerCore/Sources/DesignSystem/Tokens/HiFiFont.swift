import SwiftUI

/// The lettering printed on the hi-fi's glass: counters, ruler marks, the format line.
///
/// The typeface is Play, which the macOS shell bundles and registers. Where it is not
/// registered SwiftUI falls back to the system face at the same size, so nothing
/// breaks — it only looks plainer.
public enum HiFiFont {
    public static let regularName = "Play-Regular"
    public static let boldName = "Play-Bold"
    /// The tube look's own face, in the manner of a 1930s radio.
    public static let tubeName = "JosefinSansRoman-Regular"
    public static let tubeBoldName = "JosefinSansRoman-SemiBold"

    public static func display(_ size: CGFloat, bold: Bool = false) -> Font {
        Font.custom(bold ? boldName : regularName, fixedSize: size).monospacedDigit()
    }
}

public extension DesignTokens {
    /// The lettering of the look: Play on the glass, Josefin Sans on the tube amplifier.
    func display(_ size: CGFloat, bold: Bool = false) -> Font {
        switch look {
        case .neon: HiFiFont.display(size, bold: bold)
        case .tube: Font.custom(bold ? HiFiFont.tubeBoldName : HiFiFont.tubeName, fixedSize: size).monospacedDigit()
        }
    }

    /// The name of a screen, or of what it shows.
    func heading(_ size: CGFloat) -> Font {
        look == .tube ? display(size * 1.08, bold: true) : .system(size: size, weight: .semibold)
    }
}
