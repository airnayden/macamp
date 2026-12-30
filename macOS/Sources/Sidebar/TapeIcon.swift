// TapeIcon — a playlist drawn as a small cassette with a label of its own colours.
//
// The colours come from the playlist's id, so a playlist keeps its tape for life, on
// every screen that shows it and after it is renamed.
import DesignSystem
import SwiftUI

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
