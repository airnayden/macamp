// Words — lettering in the sizes of the design that still grows with the text size the
// listener chose in the iPhone's settings.
import DesignSystem
import SwiftUI

extension View {
    /// The system face in `size` points, larger or smaller with the listener's text size.
    func words(_ size: CGFloat, _ weight: Font.Weight = .medium) -> some View {
        modifier(ScaledWords(size: size, face: .system(weight)))
    }

    /// The name of a screen or a song, in the face of the look.
    func headingWords(_ size: CGFloat) -> some View {
        modifier(ScaledWords(size: size, face: .heading))
    }
}

private struct ScaledWords: ViewModifier {
    enum Face { case system(Font.Weight), heading }

    let size: CGFloat
    let face: Face

    @Environment(\.designTokens) private var tokens
    @ScaledMetric(relativeTo: .body) private var scale = 1.0

    /// Past this the rows would hold no more than a letter or two.
    private static let largest = 1.7

    func body(content: Content) -> some View {
        content.font(font)
    }

    private var font: Font {
        let scaled = size * min(scale, Self.largest)
        return switch face {
        case let .system(weight): .system(size: scaled, weight: weight)
        case .heading: tokens.heading(scaled)
        }
    }
}
