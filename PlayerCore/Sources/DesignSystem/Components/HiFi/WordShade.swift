// WordShade — makes the artwork darker only behind words.
//
// The picture stays bright everywhere a listener is not reading. Behind a title there is
// a soft patch of the stage colour, about as wide as the title.
//
// A list draws two or three of these per row, so they must cost nothing: the soft patch
// is computed once as a small mask and stretched, never blurred while scrolling.
import CoreGraphics
import SwiftUI

/// Where a shade ends softly instead of meeting the shade of the next row.
public enum WordShadeFade: Sendable {
    case never
    /// The first row under something without a shade.
    case above
    /// The last row of a list.
    case below
    /// A shade that stands alone.
    case around

    var stops: [Gradient.Stop] {
        switch self {
        case .never: []
        case .above: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5)]
        case .below: [.init(color: .black, location: 0.5), .init(color: .clear, location: 1)]
        case .around: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.32),
                .init(color: .black, location: 0.68),
                .init(color: .clear, location: 1),
            ]
        }
    }
}

public extension View {
    /// Shades the artwork behind this view, fading out past its left and right end.
    ///
    /// - Parameters:
    ///   - height: how tall the shade is. In a list, the height of a row: then the shades
    ///     of neighbouring rows join into one soft column instead of a stack of pills.
    ///   - minWidth: how wide it is at least, so short and long titles share a column.
    ///   - fade: which of its upper and lower edges have no neighbour to join.
    func wordShade(
        _ isOn: Bool = true,
        height: CGFloat,
        minWidth: CGFloat? = nil,
        fade: WordShadeFade = .never
    ) -> some View {
        background(alignment: .leading) {
            if isOn {
                let shade = WordShade()
                    .frame(minWidth: minWidth)
                    .frame(height: height)
                if fade == .never {
                    shade
                } else {
                    shade.mask {
                        LinearGradient(stops: fade.stops, startPoint: .top, endPoint: .bottom)
                            .padding(.horizontal, -WordShadeMask.reach)
                    }
                }
            }
        }
    }
}

struct WordShade: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let mask = WordShadeMask.image {
            let side = CGFloat(WordShadeMask.inset)
            Image(decorative: mask, scale: 1)
                .renderingMode(.template)
                .resizable(capInsets: EdgeInsets(top: 0, leading: side, bottom: 0, trailing: side))
                .foregroundStyle(tokens.hifi.stage.resolve(scheme).opacity(scheme == .dark ? 0.66 : 0.82))
                .padding(.horizontal, -WordShadeMask.reach)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

enum WordShadeMask {
    /// The two ends of the mask keep their size, in points; the middle stretches.
    static let inset = 52
    /// How far the shade reaches past the words, left and right.
    static let reach: CGFloat = 44

    static let image: CGImage? = make()

    /// 1 behind the words, 0 at both ends, with no visible edge between.
    static func alpha(at position: Double, length: Double) -> Double {
        let part = max(0, min(1, min(position, length - position) / Double(inset)))
        return part * part * (3 - 2 * part)
    }

    private static func make() -> CGImage? {
        let width = inset * 2 + 2
        let height = 2
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
        for column in 0 ..< width {
            let value = UInt8((alpha(at: Double(column) + 0.5, length: Double(width)) * 255).rounded())
            for row in 0 ..< height {
                let offset = (row * width + column) * 4
                for channel in 0 ..< 4 {
                    pixels[offset + channel] = value
                }
            }
        }
        return context.makeImage()
    }
}
