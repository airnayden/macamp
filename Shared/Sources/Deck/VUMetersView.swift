// VUMetersView — the two level meters under the cassette.
//
// Real ones: each needle follows the loudness of its own channel, with the weight of a
// needle (see `VUScale` and `VUNeedle`). Plain layers for the reason given in
// `InlineSpectrumNSView`: thirty times a second only two layers turn, and the window
// never lays itself out. The clock stops by itself once both needles lie still.
import DesignSystem
import QuartzCore
import SwiftUI
import ViewModels
import Visualizer

struct VUMetersView: StageHost {
    /// Between the two dials.
    var gap = VUDial.gap
    var isListening: Bool?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.locale) private var locale

    func makeStage() -> VUMetersStage {
        let view = VUMetersStage()
        let visualizer = environment.visualizer
        let engine = environment.engine
        view.level = { visualizer.sampleLevel(channelCount: Int(engine.currentConnectionFormat.channelCount)) }
        return view
    }

    func updateStage(_ view: VUMetersStage) {
        view.names = [NowPlayingStrings.leftChannel, NowPlayingStrings.rightChannel].map { name in
            var name = name
            name.locale = locale
            return String(localized: name)
        }
        view.gap = gap
        view.look = tokens.look
        view.isListening = isListening ?? environment.player.isPlaying
    }
}

/// The printed dial, in units of 260 by 132.
enum VUDial {
    static let size = CGSize(width: 260, height: 132)
    /// The needle's pivot lies below the dial, out of sight.
    static let pivot = CGPoint(x: 130, y: 158)
    static let radius: CGFloat = 118
    static let needleLength: CGFloat = 124
    /// Between the two dials, in points.
    static let gap: CGFloat = 16

    private static let ink = ColorValue(hex: 0x3A1D10)

    /// The loud end, in the red of each look.
    private static func red(_ look: HiFiLook) -> ColorValue {
        ColorValue(hex: look == .tube ? 0xC22B1A : 0xB01650)
    }

    static func point(_ angle: Double, _ distance: CGFloat) -> CGPoint {
        let turn = angle * .pi / 180
        return CGPoint(x: pivot.x + distance * sin(turn), y: pivot.y - distance * cos(turn))
    }

    @MainActor
    static func draw(name: String, look: HiFiLook, in context: CGContext) {
        let red = red(look)
        drawLight(context)
        let first = VUScale.marks.first?.angle ?? -44
        let last = VUScale.marks.last?.angle ?? 44
        arc(context, from: first, to: VUScale.redAngle, width: 2, ink)
        arc(context, from: VUScale.redAngle, to: last, width: 5, red)
        for mark in VUScale.marks {
            let color = mark.angle >= VUScale.redAngle ? red : ink
            context.line(from: point(mark.angle, radius), to: point(mark.angle, radius + 9), width: 2, color)
            let words = words(mark.label, size: 11, bold: true, color, look)
            let place = point(mark.angle, radius + 19)
            words.draw(at: CGPoint(x: place.x - words.size().width / 2, y: place.y - words.size().height / 2 - 1))
        }
        let words = words(name, size: 13, bold: false, ink, look)
        words.draw(at: CGPoint(x: 16, y: 102 - words.size().height * 0.76))
    }

    /// The dark cover over the pivot, in front of the needle.
    static func hood(scale: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 133))
        path.addLine(to: CGPoint(x: 0, y: 118))
        path.addQuadCurve(to: CGPoint(x: 260, y: 118), control: CGPoint(x: 130, y: 102))
        path.addLine(to: CGPoint(x: 260, y: 133))
        path.closeSubpath()
        var grow = CGAffineTransform(scaleX: scale, y: scale)
        return path.copy(using: &grow) ?? path
    }

    /// Lit from below by a small lamp.
    private static func drawLight(_ context: CGContext) {
        let stops: [(color: ColorValue, at: CGFloat)] = [
            (ColorValue(hex: 0xFFF0D2), 0), (ColorValue(hex: 0xEDAE62), 1),
        ]
        guard let light = LayerDrawing.gradient(stops) else { return }
        context.saveGState()
        context.translateBy(x: 130, y: 132)
        context.scaleBy(x: 260, y: 132)
        context.drawRadialGradient(
            light, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1,
            options: .drawsAfterEndLocation
        )
        context.restoreGState()
    }

    private static func arc(
        _ context: CGContext, from start: Double, to end: Double, width: CGFloat, _ color: ColorValue
    ) {
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.addArc(
            center: pivot,
            radius: radius,
            startAngle: (start - 90) * .pi / 180,
            endAngle: (end - 90) * .pi / 180,
            clockwise: false
        )
        context.strokePath()
    }

    private static func words(
        _ text: String, size: CGFloat, bold: Bool, _ color: ColorValue, _ look: HiFiLook
    ) -> NSAttributedString {
        let name = switch look {
        case .neon: bold ? HiFiFont.boldName : HiFiFont.regularName
        case .tube: HiFiFont.tubeBoldName
        }
        return LayerDrawing.words(text, face: name, size: size, bold: bold, color)
    }
}

final class VUMetersStage: StageView {
    private struct Meter {
        let dial = CALayer()
        let needle = CALayer()
        let hood = CAShapeLayer()
        var movement = VUNeedle()
    }

    private var meters = [Meter(), Meter()]
    private var drawnSize = CGSize.zero
    private var drawnScale: CGFloat = 0

    var level: () -> StereoLevel = { .silence }

    var names = ["", ""] {
        didSet { if oldValue != names { redraw() } }
    }

    var gap = VUDial.gap {
        didSet { if oldValue != gap { redraw() } }
    }

    var look = HiFiLook.neon {
        didSet { if oldValue != look { redraw() } }
    }

    private func redraw() {
        drawnSize = .zero
        arrangeSoon()
    }

    /// While music plays the needles follow it; without it they sink back and lie still.
    var isListening = false {
        didSet { if oldValue != isListening { startClock() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        for meter in meters {
            meter.dial.masksToBounds = true
            meter.dial.cornerRadius = 8
            meter.dial.cornerCurve = .continuous
            meter.dial.borderWidth = 1
            meter.dial.borderColor = HiFiColors.standard.glassBorder.cgColor
            meter.needle.backgroundColor = ColorValue(hex: 0x1A0E0A).cgColor
            meter.needle.anchorPoint = CGPoint(x: 0.5, y: 1)
            meter.needle.allowsEdgeAntialiasing = true
            meter.hood.fillColor = ColorValue(hex: 0x151216).cgColor
            meter.dial.addSublayer(meter.needle)
            meter.dial.addSublayer(meter.hood)
            stage.addSublayer(meter.dial)
        }
    }

    override func wake() {
        startClock()
    }

    override func arrange() {
        let width = (bounds.width - gap) / 2
        let scale = pixelScale
        guard width > 1, drawnSize != bounds.size || drawnScale != scale else { return }
        drawnSize = bounds.size
        drawnScale = scale
        let unit = width / VUDial.size.width
        for (index, meter) in meters.enumerated() {
            let size = CGSize(width: width, height: VUDial.size.height * unit)
            meter.dial.frame = CGRect(
                origin: CGPoint(x: CGFloat(index) * (width + gap), y: 0), size: size
            )
            meter.dial.contentsScale = scale
            meter.dial.contents = LayerDrawing.image(size: size, scale: scale) { context in
                context.scaleBy(x: unit, y: unit)
                VUDial.draw(name: names.indices.contains(index) ? names[index] : "", look: look, in: context)
            }
            // Turning about its own foot, which is the pivot below the dial.
            meter.needle.bounds = CGRect(x: 0, y: 0, width: 2 * unit, height: VUDial.needleLength * unit)
            meter.needle.position = CGPoint(x: VUDial.pivot.x * unit, y: VUDial.pivot.y * unit)
            meter.hood.path = VUDial.hood(scale: unit)
            meter.hood.contentsScale = scale
            point(meter)
        }
    }

    private func point(_ meter: Meter) {
        meter.needle.transform = CATransform3DMakeRotation(meter.movement.angle * .pi / 180, 0, 0, 1)
    }

    override func tick(elapsed: Double) {
        let sound = isListening ? level() : .silence
        for (index, loudness) in [sound.left, sound.right].enumerated() {
            meters[index].movement.follow(VUScale.angle(forLevel: Double(loudness)), elapsed: elapsed)
        }
        CALayer.still { meters.forEach(point) }
        if !isListening, meters.allSatisfy(\.movement.isAtRest) { stopClock() }
    }
}
