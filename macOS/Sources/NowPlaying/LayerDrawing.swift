// LayerDrawing — still pictures for the layers of the full player.
//
// The moving parts there (reels, needles, city lights) are plain layers that only move;
// what they show is drawn once, here, and again only when its size or its words change.
import AppKit
import DesignSystem

enum LayerDrawing {
    /// Draws an image in points, with the origin at the top left like a view.
    @MainActor
    static func image(size: CGSize, scale: CGFloat, draw: (CGContext) -> Void) -> CGImage? {
        guard let context = bitmap(width: size.width * scale, height: size.height * scale) else { return nil }
        context.translateBy(x: 0, y: size.height * scale)
        context.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        draw(context)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }

    static func bitmap(width: CGFloat, height: CGFloat) -> CGContext? {
        guard width >= 1, height >= 1, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(
            data: nil,
            width: Int(width.rounded(.up)),
            height: Int(height.rounded(.up)),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )
    }

    static func gradient(_ stops: [(color: ColorValue, at: CGFloat)]) -> CGGradient? {
        CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: stops.map(\.color.cgColor) as CFArray,
            locations: stops.map(\.at)
        )
    }
}

extension ColorValue {
    var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: opacity)
    }
}

extension CGContext {
    func fill(_ rect: CGRect, radius: CGFloat = 0, _ color: ColorValue) {
        setFillColor(color.cgColor)
        addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        fillPath()
    }

    func circle(_ centre: CGPoint, radius: CGFloat, _ color: ColorValue) {
        setFillColor(color.cgColor)
        fillEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }

    func line(from start: CGPoint, to end: CGPoint, width: CGFloat, _ color: ColorValue) {
        setStrokeColor(color.cgColor)
        setLineWidth(width)
        move(to: start)
        addLine(to: end)
        strokePath()
    }
}

extension CALayer {
    /// Changes layers at once, without the quarter of a second they would take by themselves.
    static func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
