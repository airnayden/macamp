// CassetteView — the cassette in the deck, with reels that turn.
//
// A plain AppKit view of layers. The system turns the hubs by itself, so a playing tape
// costs the app nothing, and nothing here ever makes the window lay itself out again
// (see `InlineSpectrumNSView` for what that costs). A new tape drops in from above; the
// other side of the same tape comes round with a turn.
import AppKit
import DesignSystem
import SwiftUI
import ViewModels

struct CassetteView: NSViewRepresentable {
    let face: CassetteFace
    let side: Tape.Side
    /// How much of this side has been played, `0...1`.
    let played: Double
    /// Tells one tape from the next, whatever is written on it.
    let tapeID: String
    let isTurning: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context _: Context) -> CassetteNSView {
        CassetteNSView()
    }

    func updateNSView(_ view: CassetteNSView, context _: Context) {
        view.show(face, side: side, played: played, tapeID: tapeID, animated: !reduceMotion)
        view.isTurning = isTurning && !reduceMotion
    }
}

final class CassetteNSView: NSView {
    private let cartridge = CALayer()
    private let shell = CALayer()
    private let opening = CALayer()
    private let reels = [CALayer(), CALayer()]
    private let hubs = [CALayer(), CALayer()]

    private var face: CassetteFace?
    private var side = Tape.Side.front
    private var played = 0.0
    private var tapeID: String?
    private var drawnScale: CGFloat = 0
    private var drawnWidth: CGFloat = 0

    private static let dropTime = 0.95
    private static let turnTime = 1.0
    private static let hubTurn = 3.6

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.sublayerTransform.m34 = -1 / 1300
        for reel in reels {
            reel.backgroundColor = ColorValue(hex: 0x4B2F2A).cgColor
            opening.addSublayer(reel)
        }
        opening.masksToBounds = true
        cartridge.addSublayer(shell)
        cartridge.addSublayer(opening)
        hubs.forEach(cartridge.addSublayer)
        layer?.addSublayer(cartridge)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    var isTurning = false {
        didSet { if oldValue != isTurning { turnHubs() } }
    }

    func show(_ face: CassetteFace, side: Tape.Side, played: Double, tapeID: String, animated: Bool) {
        let isNewTape = self.tapeID != tapeID
        let isFirst = self.tapeID == nil
        let turnsOver = !isNewTape && self.side != side
        let looksDifferent = self.face != face || self.side != side
        let before = snapshot
        self.face = face
        self.side = side
        self.played = played
        self.tapeID = tapeID
        if looksDifferent { drawnWidth = 0 }
        CALayer.still { arrange() }
        guard animated, !isFirst, opening.bounds.width > 0 else { return }
        if isNewTape {
            dropIn()
        } else if turnsOver {
            turnOver(from: before)
        }
    }

    override func layout() {
        super.layout()
        CALayer.still { arrange() }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Layers forget their endless animations while they are in no window.
        turnHubs()
    }

    // MARK: Standing still

    private func arrange() {
        guard bounds.width > 1, let face else { return }
        let unit = bounds.width / CassetteFace.size.width
        let scale = window?.backingScaleFactor ?? 2
        cartridge.bounds = CGRect(origin: .zero, size: bounds.size)
        cartridge.position = CGPoint(x: bounds.midX, y: bounds.midY)
        shell.frame = cartridge.bounds
        opening.frame = CassetteFace.window.insetBy(dx: 1.5, dy: 1.5).scaled(unit)
        opening.cornerRadius = opening.bounds.height / 2
        for (index, share) in [1 - played, played].enumerated() {
            let radius = CassetteFace.reelRadius(share) * unit
            let centre = CassetteFace.hubs[index]
            reels[index].bounds = CGRect(x: 0, y: 0, width: radius * 2, height: radius * 2)
            reels[index].cornerRadius = radius
            reels[index].position = CGPoint(
                x: centre.x * unit - opening.frame.minX,
                y: centre.y * unit - opening.frame.minY
            )
            let hub = CassetteFace.hubRadius * unit
            hubs[index].bounds = CGRect(x: 0, y: 0, width: hub * 2, height: hub * 2)
            hubs[index].position = CGPoint(x: centre.x * unit, y: centre.y * unit)
        }
        guard drawnWidth != bounds.width || drawnScale != scale else { return }
        drawnWidth = bounds.width
        drawnScale = scale
        shell.contentsScale = scale
        shell.contents = LayerDrawing.image(size: bounds.size, scale: scale) { context in
            context.scaleBy(x: unit, y: unit)
            face.draw(side, in: context)
        }
        let size = CassetteFace.hubRadius * 2
        let wheel = LayerDrawing.image(size: CGSize(width: size * unit, height: size * unit), scale: scale) { context in
            context.scaleBy(x: unit, y: unit)
            CassetteFace.drawHub(in: context)
        }
        for hub in hubs {
            hub.contentsScale = scale
            hub.contents = wheel
        }
    }

    // MARK: Moving

    private func turnHubs() {
        for hub in hubs {
            if isTurning, window != nil {
                guard hub.animation(forKey: "turn") == nil else { continue }
                let from = hub.value(forKeyPath: "transform.rotation.z") as? Double ?? 0
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = from
                spin.toValue = from - 2 * Double.pi
                spin.duration = Self.hubTurn
                spin.repeatCount = .infinity
                // Slow enough to look smooth at thirty pictures a second, for a quarter of
                // the work a fast display would ask for.
                spin.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
                hub.add(spin, forKey: "turn")
            } else if hub.animation(forKey: "turn") != nil {
                // Stops where it is instead of jumping back to upright.
                let angle = hub.presentation()?.value(forKeyPath: "transform.rotation.z") as? Double ?? 0
                CALayer.still { hub.setValue(angle, forKeyPath: "transform.rotation.z") }
                hub.removeAnimation(forKey: "turn")
            }
        }
    }

    private func dropIn() {
        let drop = CABasicAnimation(keyPath: "transform.translation.y")
        drop.fromValue = -bounds.height * 1.22
        drop.toValue = 0
        drop.duration = Self.dropTime
        drop.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
        cartridge.add(drop, forKey: "move")
    }

    /// What the reels and the label looked like a moment ago.
    private struct Snapshot {
        let contents: Any?
        let reels: [CGRect]
    }

    private var snapshot: Snapshot {
        Snapshot(contents: shell.contents, reels: reels.map(\.bounds))
    }

    /// Half a turn, during which the edge faces the listener: that is the moment the label
    /// and the reels change to the other side's.
    private func turnOver(from before: Snapshot) {
        let turn = CAKeyframeAnimation(keyPath: "transform")
        turn.values = [0, Double.pi / 2, -Double.pi / 2, 0].map(turned)
        turn.keyTimes = [0, 0.5, 0.5, 1]
        turn.timingFunctions = [
            CAMediaTimingFunction(name: .easeIn),
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .easeOut),
        ]
        turn.duration = Self.turnTime
        cartridge.add(turn, forKey: "move")

        hold(before.contents, on: shell, "contents")
        for (reel, bounds) in zip(reels, before.reels) {
            hold(bounds, on: reel, "bounds")
            hold(bounds.width / 2, on: reel, "cornerRadius")
        }
    }

    /// The near edge looks larger than the far one, as on a real cassette in the hand.
    private func turned(by angle: Double) -> NSValue {
        var depth = CATransform3DIdentity
        depth.m34 = -1 / (bounds.width * 2.6)
        return NSValue(caTransform3D: CATransform3DRotate(depth, angle, 0, 1, 0))
    }

    /// Keeps showing an old value for the first half of the turn.
    private func hold(_ value: Any?, on layer: CALayer, _ key: String) {
        guard let value else { return }
        let hold = CABasicAnimation(keyPath: key)
        hold.fromValue = value
        hold.toValue = value
        hold.duration = Self.turnTime / 2
        layer.add(hold, forKey: "hold.\(key)")
    }
}

private extension CGRect {
    func scaled(_ factor: CGFloat) -> CGRect {
        CGRect(x: minX * factor, y: minY * factor, width: width * factor, height: height * factor)
    }
}
