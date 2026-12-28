import SwiftUI

/// The lettering printed on the hi-fi's glass: counters, ruler marks, the format line.
///
/// The typeface is Play, which the macOS shell bundles and registers. Where it is not
/// registered SwiftUI falls back to the system face at the same size, so nothing
/// breaks — it only looks plainer.
public enum HiFiFont {
    public static let regularName = "Play-Regular"
    public static let boldName = "Play-Bold"

    public static func display(_ size: CGFloat, bold: Bool = false) -> Font {
        Font.custom(bold ? boldName : regularName, fixedSize: size).monospacedDigit()
    }
}
