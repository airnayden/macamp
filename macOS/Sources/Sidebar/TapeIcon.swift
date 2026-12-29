// TapeIcon — a playlist drawn as a small cassette with a label of its own colours.
//
// The colours come from the playlist's id, so a playlist keeps its tape for life, on
// every screen that shows it and after it is renamed.
import DesignSystem
import SwiftUI

/// The three colours of a cassette's paper label.
struct TapeLabel: Equatable {
    let band: ColorValue
    let stripe: ColorValue
    let shell: ColorValue

    static let all: [TapeLabel] = [
        TapeLabel(0xFF2E88, 0xFF9A4D, 0x14407A),
        TapeLabel(0x3ED0BC, 0xFF8F66, 0x1F6F6B),
        TapeLabel(0xFFD84F, 0x93A8BE, 0x2B323D),
        TapeLabel(0xFF6242, 0xFFC94A, 0x6B1B17),
        TapeLabel(0xF79DB4, 0x4CC38A, 0x1E6B48),
        TapeLabel(0x8E7BFF, 0x5FD8FF, 0x2C2470),
        TapeLabel(0xFF8A2B, 0xFFE0A3, 0x5A2A0C),
    ]

    private init(_ band: UInt32, _ stripe: UInt32, _ shell: UInt32) {
        self.band = ColorValue(hex: band)
        self.stripe = ColorValue(hex: stripe)
        self.shell = ColorValue(hex: shell)
    }

    /// A label printed in the colours of a cover, for an album or a single song.
    init(glow: CoverGlow) {
        band = glow.high
        stripe = glow.low
        shell = glow.high.mixed(with: ColorValue(hex: 0x0B0710), amount: 0.64)
    }

    static func label(forPlaylist id: Int64?) -> TapeLabel {
        all[Int((id ?? 0).magnitude % UInt64(all.count))]
    }
}

struct TapeIcon: View {
    let label: TapeLabel
    var width: CGFloat = 24

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 24
            func box(_ left: CGFloat, _ top: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
                Path(
                    roundedRect: CGRect(x: left * unit, y: top * unit, width: width * unit, height: height * unit),
                    cornerRadius: radius * unit
                )
            }
            context.fill(box(0, 0, 24, 16, 2), with: .color(label.shell.color))
            context.stroke(
                box(0.5, 0.5, 23, 15, 1.6),
                with: .color(label.shell.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.45).color),
                lineWidth: unit
            )
            context.fill(box(2.5, 2.3, 19, 5.4, 0.8), with: .color(label.band.color))
            context.fill(box(2.5, 7.7, 19, 2.6, 0.4), with: .color(label.stripe.color))
            context.fill(box(6, 4, 12, 4.6, 2.3), with: .color(ColorValue(hex: 0x0B070F).color))
            for centre in [9.0, 15.0] {
                let hub = CGRect(x: (centre - 1.3) * unit, y: 5 * unit, width: 2.6 * unit, height: 2.6 * unit)
                context.fill(Path(ellipseIn: hub), with: .color(ColorValue(hex: 0xF4ECE0).color))
            }
            context.fill(box(7.5, 12.4, 9, 3.6, 0.6), with: .color(ColorValue(hex: 0x0B070F, opacity: 0.45).color))
        }
        .frame(width: width, height: width * 2 / 3)
        .accessibilityHidden(true)
    }
}
