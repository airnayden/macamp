// NightPicture — the MacAMP street at one time of night, with its lights off and on.
//
// The picture is one flat image, so a light is made by painting its glow over it once,
// off the main thread, and keeping both: the street as it is, and the street with
// everything lit. Fading one into the other is then all that playing music has to do, and
// that costs next to nothing. Blending "screen" is linear in the strength of a light, so a
// half faded-in picture is exactly a half as bright light, not an approximation.
//
// Places are in pixels of the 1536 by 1024 artwork.
import CoreGraphics
import DesignSystem
import Foundation

struct NightPicture {
    static let size = CGSize(width: 1536, height: 1024)

    let base: CGImage
    let lit: CGImage
    /// The car's two tail lights, each for its place in ``tailFrames``. Apart from the rest,
    /// because they follow the beat harder.
    let tails: [CGImage]
}

extension NightPicture {
    static let tailFrames = tailLights(.neon).map(\.visibleFrame)

    /// The words under the name with the line of sound below them, and room to fade out around both.
    static let motto = CGRect(x: 424, y: 798, width: 688, height: 212)

    /// The windows of a tower: where its lit rows may go, `foot` being the lowest.
    struct Tower {
        let frame: CGRect
        static let pitch: CGFloat = 6

        var rows: Int {
            Int(frame.height / Self.pitch)
        }
    }

    static let towers: [Tower] = {
        let foot: CGFloat = 671.7
        // Left edge, width and height of the nine that stand free.
        let places: [[CGFloat]] = [
            [57, 40, 118], [133, 35, 160], [187, 36, 105], [240, 37, 154], [291, 28, 54],
            [332, 32, 84], [404, 26, 46], [449, 29, 78], [498, 22, 42],
        ]
        return places.map { place in
            let height = ((place[2] - 8) / Tower.pitch).rounded(.down) * Tower.pitch
            return Tower(frame: CGRect(x: place[0] + 4, y: foot - height, width: place[1] - 8, height: height))
        }
    }()

    /// Every window of a tower lit, on nothing.
    static func windows(of tower: Tower) -> CGImage? {
        let sharpness: CGFloat = 2
        guard let context = LayerDrawing.bitmap(
            width: tower.frame.width * sharpness, height: tower.frame.height * sharpness
        ) else { return nil }
        context.scaleBy(x: sharpness, y: sharpness)
        context.setFillColor(ColorValue(hex: 0xFFC480, opacity: 0.9).cgColor)
        for bottom in stride(from: 0, to: tower.frame.height, by: Tower.pitch) {
            for left in stride(from: 0, to: tower.frame.width, by: 6) {
                context.fill(CGRect(x: left, y: bottom, width: 3, height: 2))
            }
        }
        return context.makeImage()
    }
}

// MARK: - Painting

extension NightPicture {
    private struct Light {
        let centre: CGPoint
        let size: CGSize
        let inner: ColorValue
        var middle: ColorValue?

        var frame: CGRect {
            CGRect(
                x: centre.x - size.width / 2, y: centre.y - size.height / 2,
                width: size.width, height: size.height
            )
        }

        /// The part of it that lies on the artwork.
        var visibleFrame: CGRect {
            frame.intersection(CGRect(origin: .zero, size: NightPicture.size)).integral
        }

        /// - Parameter isOpaque: the bare colours, for when their strength is masked in later.
        func gradient(isOpaque: Bool = false) -> CGGradient? {
            func shown(_ color: ColorValue) -> ColorValue {
                isOpaque ? color.opacity(1) : color
            }
            let edge = (middle ?? inner).opacity(0)
            guard let middle else { return LayerDrawing.gradient([(shown(inner), 0), (shown(edge), 1)]) }
            return LayerDrawing.gradient([(shown(inner), 0), (shown(middle), 0.52), (shown(edge), 1)])
        }
    }

    /// Paints both states of the street. Takes a few hundredths of a second.
    static func make(artwork: CGImage, scene: NightScene, glow: CoverGlow, look: HiFiLook) -> NightPicture? {
        guard let context = LayerDrawing.bitmap(width: size.width, height: size.height) else { return nil }
        let whole = CGRect(origin: .zero, size: size)
        context.interpolationQuality = .high
        context.draw(artwork, in: whole)
        // From here on with the origin at the top left, as the artwork is measured.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.setBlendMode(.screen)
        if let sky = sky(scene, look) {
            context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
        guard let base = context.makeImage() else { return nil }

        for light in lights(glow) {
            paint(light, on: context, isOpaque: false)
        }
        guard let lit = context.makeImage() else { return nil }
        return NightPicture(base: base, lit: lit, tails: tailLights(look).compactMap { patch($0, over: base) })
    }

    private static func sky(_ scene: NightScene, _ look: HiFiLook) -> CGGradient? {
        if look == .tube { return amberSky(scene) }
        return neonSky(scene)
    }

    /// The street in amber stays amber: only how bright it is goes with the hour.
    private static func amberSky(_ scene: NightScene) -> CGGradient? {
        switch scene {
        case .night: nil
        case .sunset: LayerDrawing.gradient([
                (ColorValue(hex: 0x5A2408), 0), (ColorValue(hex: 0x9A4A14), 0.32), (ColorValue(hex: 0xC4782A), 0.58),
                (ColorValue(hex: 0x3A1C0A), 0.74), (ColorValue(hex: 0x120804), 1),
            ])
        case .dawn: LayerDrawing.gradient([
                (ColorValue(hex: 0x2A2018), 0), (ColorValue(hex: 0x5C4630), 0.3), (ColorValue(hex: 0x94734A), 0.56),
                (ColorValue(hex: 0x30241A), 0.72), (ColorValue(hex: 0x0E0A07), 1),
            ])
        }
    }

    private static func neonSky(_ scene: NightScene) -> CGGradient? {
        switch scene {
        case .night: nil
        case .sunset: LayerDrawing.gradient([
                (ColorValue(hex: 0x5A2352), 0), (ColorValue(hex: 0xA53A4C), 0.3), (ColorValue(hex: 0xC4622F), 0.58),
                (ColorValue(hex: 0x3A1530), 0.74), (ColorValue(hex: 0x12060F), 1),
            ])
        case .dawn: LayerDrawing.gradient([
                (ColorValue(hex: 0x16244E), 0), (ColorValue(hex: 0x34508A), 0.28), (ColorValue(hex: 0x8A5A78), 0.5),
                (ColorValue(hex: 0xA86E58), 0.6), (ColorValue(hex: 0x2A2038), 0.7), (ColorValue(hex: 0x0A0A16), 1),
            ])
        }
    }

    /// The sun, the bolt and the sign on the hotel, in the colours of the cover.
    private static func lights(_ glow: CoverGlow) -> [Light] {
        [
            Light(
                centre: CGPoint(x: 328, y: 533), size: CGSize(width: 640, height: 640),
                inner: glow.low.opacity(0.8), middle: glow.high.opacity(0.28)
            ),
            Light(
                centre: CGPoint(x: 790, y: 378), size: CGSize(width: 860, height: 860),
                inner: glow.high.opacity(0.46)
            ),
            Light(
                centre: CGPoint(x: 1435, y: 518), size: CGSize(width: 340, height: 280),
                inner: glow.high.opacity(0.64)
            ),
        ]
    }

    /// Pink as the street's neon, or the red of a glowing coal in the amber one.
    private static func tailLights(_ look: HiFiLook) -> [Light] {
        let inner = ColorValue(hex: look == .tube ? 0xFF6A2A : 0xFF3C6E)
        let middle = ColorValue(hex: look == .tube ? 0xE0380C : 0xFF145A, opacity: 0.4)
        return [
            Light(
                centre: CGPoint(x: 34, y: 845), size: CGSize(width: 190, height: 120),
                inner: inner, middle: middle
            ),
            Light(
                centre: CGPoint(x: 250, y: 846), size: CGSize(width: 300, height: 130),
                inner: inner, middle: middle
            ),
        ]
    }

    private static func paint(_ light: Light, on context: CGContext, isOpaque: Bool) {
        guard let gradient = light.gradient(isOpaque: isOpaque) else { return }
        context.saveGState()
        context.translateBy(x: light.centre.x, y: light.centre.y)
        context.scaleBy(x: light.size.width / 2, y: light.size.height / 2)
        context.drawRadialGradient(
            gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: []
        )
        context.restoreGState()
    }

    /// The street under a light at full strength, seen only as far as the light reaches.
    /// Laid over the street it gives the same colours as blending the light into it.
    private static func patch(_ light: Light, over base: CGImage) -> CGImage? {
        let frame = light.visibleFrame
        guard let context = LayerDrawing.bitmap(width: frame.width, height: frame.height),
              let part = base.cropping(to: frame)
        else { return nil }
        context.draw(part, in: CGRect(origin: .zero, size: frame.size))
        context.translateBy(x: 0, y: frame.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -frame.minX, y: -frame.minY)
        context.setBlendMode(.screen)
        paint(light, on: context, isOpaque: true)
        context.setBlendMode(.destinationIn)
        // The mask has to reach the corners too, or they would keep the bare street.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setBlendMode(.normal)
        paint(light, on: context, isOpaque: false)
        context.endTransparencyLayer()
        return context.makeImage()
    }
}

extension NightScene {
    /// The water behind the motto, from its top down.
    func water(_ look: HiFiLook) -> [ColorValue] {
        if look == .tube { return [ColorValue(hex: 0x140A05), ColorValue(hex: 0x0A0503)] }
        return switch self {
        case .dawn: [ColorValue(hex: 0x120B2B), ColorValue(hex: 0x0B0719)]
        case .sunset: [ColorValue(hex: 0x1A0B26), ColorValue(hex: 0x0E0617)]
        case .night: [ColorValue(hex: 0x08031E), ColorValue(hex: 0x070311)]
        }
    }
}
