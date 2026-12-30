// The magic eye: the green tuning indicator of old radios, in place of the spectrum in the
// tube look. Its shadow is wide open in silence and closes as the music gets louder.
import AppKit
import DesignSystem
import SwiftUI

extension InlineSpectrumNSView {
    func drawEye(_ context: CGContext) {
        let side = min(bounds.width, bounds.height)
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let outer = side / 2 - 1
        let inner = outer * 0.38
        let loudness = min(1, max(0, (bars.max() ?? 2) - 2) / 26)
        // The shadow hangs at the foot; y grows downwards here.
        let halfShadow = CGFloat.pi * (0.27 - 0.25 * loudness)
        let light = CGMutablePath()
        light.addArc(
            center: middle, radius: outer,
            startAngle: .pi / 2 + halfShadow, endAngle: .pi / 2 - halfShadow + 2 * .pi, clockwise: false
        )
        light.addArc(
            center: middle, radius: inner,
            startAngle: .pi / 2 - halfShadow + 2 * .pi, endAngle: .pi / 2 + halfShadow, clockwise: true
        )
        light.closeSubpath()

        context.setFillColor(CGColor(red: 0.02, green: 0.07, blue: 0.05, alpha: 1))
        context.fillEllipse(in: bounds)
        context.saveGState()
        context.addPath(light)
        context.clip()
        let glow = isActive ? 1.0 : 0.45
        let colors = [
            CGColor(red: 0.16, green: 0.55, blue: 0.40, alpha: glow),
            CGColor(red: 0.62, green: 0.98, blue: 0.80, alpha: glow),
            CGColor(red: 0.20, green: 0.68, blue: 0.48, alpha: glow),
        ]
        if let ring = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors as CFArray,
            locations: nil
        ) {
            context.drawRadialGradient(
                ring, startCenter: middle, startRadius: inner, endCenter: middle, endRadius: outer, options: []
            )
        }
        context.restoreGState()
        context.setFillColor(CGColor(red: 0.03, green: 0.03, blue: 0.03, alpha: 1))
        context.fillEllipse(in: CGRect(x: middle.x - inner, y: middle.y - inner, width: inner * 2, height: inner * 2))
    }
}

/// The eye in its brass ring.
struct MagicEye: View {
    let size: CGFloat

    var body: some View {
        InlineSpectrumHost(isEye: true)
            .frame(width: size - 12, height: size - 12)
            .clipShape(Circle())
            .padding(6)
            .background {
                Circle()
                    .fill(LinearGradient(stops: Brass.turned, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .black.opacity(0.6), radius: 4, y: 2)
            }
            .background {
                Circle().fill(ColorValue(hex: 0x4FE0A8, opacity: 0.25).color).blur(radius: 10)
            }
    }
}
