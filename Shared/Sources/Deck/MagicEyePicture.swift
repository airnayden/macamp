// The magic eye: the green tuning indicator of old radios, in place of the spectrum in the
// tube look. Its shadow is wide open in silence and closes as the music gets louder.
import CoreGraphics

enum MagicEyePicture {
    /// - Parameter loudness: `0...1`.
    static func draw(in context: CGContext, bounds: CGRect, loudness: CGFloat, isLit: Bool) {
        let side = min(bounds.width, bounds.height)
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let outer = side / 2 - 1
        let inner = outer * 0.38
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
        let glow = isLit ? 1.0 : 0.45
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
