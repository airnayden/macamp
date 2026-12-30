// NightStageView — the MacAMP street as the full player's background, moving with the music.
//
// The city's towers are an equalizer, the sun, the bolt and the hotel sign follow the
// bass, and the car's tail lights the beat (see `StageLights`). Every light is a layer
// whose picture was painted beforehand (see `NightPicture`), so a frame of music changes a
// few opacities and nothing is drawn. With reduced motion, or when Settings say so, the lights
// stay on, evenly.
//
// It is also what notices that somebody moved the pointer: it lies under everything and
// covers the whole window, so nothing on top can hide the pointer from it.
import AppKit
import DesignSystem
import QuartzCore
import SwiftUI
import ViewModels
import Visualizer

struct NightStageView: NSViewRepresentable {
    let scene: NightScene
    /// Free room on the left, as a share of the width, that the picture steps aside for.
    var inset = 0.0
    let onPointer: (NightStagePointer) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.coverGlow) private var glow
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context _: Context) -> NightStageNSView {
        let view = NightStageNSView()
        let visualizer = environment.visualizer
        view.sample = { visualizer.sample() }
        return view
    }

    func updateNSView(_ view: NightStageNSView, context _: Context) {
        view.onPointer = onPointer
        view.moves = settings.lightsFollowMusic && !reduceMotion
        view.isListening = environment.player.isPlaying
        view.setInset(inset, animated: !reduceMotion)
        view.show(scene, glow: glow, look: tokens.look)
    }
}

enum NightStagePointer { case moved, left }

final class NightStageNSView: NSView {
    private let picture = CALayer()
    private let base = CALayer()
    private let lit = CALayer()
    private let tails = [CALayer(), CALayer()]
    /// Shows a tower from its foot up to a height; the windows inside never move.
    private let towers = NightPicture.towers.map { _ in CALayer() }

    private var lights = StageLights()
    private var painted: Painted?
    private var painting: Task<Void, Never>?
    private var inset = 0.0
    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0

    private static let interval = 1.0 / 30.0

    private struct Painted: Equatable {
        let scene: NightScene
        let glow: CoverGlow
        let look: HiFiLook
    }

    var sample: () -> [Float] = { [] }
    var onPointer: (NightStagePointer) -> Void = { _ in }

    var isListening = false {
        didSet { if oldValue != isListening { startClock() } }
    }

    var moves = true {
        didSet { if oldValue != moves { startClock() } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.backgroundColor = HiFiColors.standard.stage.dark.cgColor
        layer?.addSublayer(picture)
        [base, lit].forEach(picture.addSublayer)
        tails.forEach(picture.addSublayer)
        for (tower, layer) in zip(NightPicture.towers, towers) {
            layer.masksToBounds = true
            let windows = CALayer()
            windows.contents = NightPicture.windows(of: tower)
            windows.magnificationFilter = .linear
            layer.addSublayer(windows)
            picture.addSublayer(layer)
        }
        setAccessibilityElement(false)
        shine()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    deinit {
        painting?.cancel()
    }

    private static let artwork = picture(named: "Splash")
    private static let amberArtwork = picture(named: "SplashTube")

    private static func picture(named name: String) -> CGImage? {
        NSImage(named: name)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    override var isFlipped: Bool {
        true
    }

    // MARK: Picture

    func show(_ scene: NightScene, glow: CoverGlow, look: HiFiLook) {
        let wanted = Painted(scene: scene, glow: glow, look: look)
        guard painted != wanted, let artwork = look == .tube ? Self.amberArtwork : Self.artwork else { return }
        // Nothing of the other look may show while the new one is being painted.
        if painted?.look != look { base.contents = artwork }
        painted = wanted
        painting?.cancel()
        painting = Task { [weak self] in
            let made = await Task.detached(priority: .userInitiated) {
                NightPicture.make(artwork: artwork, scene: scene, glow: glow, look: look)
            }.value
            guard !Task.isCancelled, let made else { return }
            self?.hang(made)
        }
    }

    private func hang(_ made: NightPicture) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        base.contents = made.base
        lit.contents = made.lit
        for (tail, image) in zip(tails, made.tails) {
            tail.contents = image
        }
        CATransaction.commit()
        CALayer.still { arrange() }
    }

    func setInset(_ inset: Double, animated: Bool) {
        guard self.inset != inset else { return }
        self.inset = inset
        guard animated, window != nil else { return CALayer.still { arrange() } }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        arrange()
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CALayer.still { arrange() }
    }

    private func arrange() {
        let aside = bounds.width * inset
        let frame = StageGeometry.frame(in: CGSize(width: bounds.width - aside, height: bounds.height))
        picture.frame = frame.offsetBy(dx: aside, dy: 0)
        base.frame = picture.bounds
        lit.frame = picture.bounds
        for (tail, light) in zip(tails, NightPicture.tailFrames) {
            tail.frame = light.applying(measure)
        }
        shine()
    }

    /// From pixels of the artwork to points of the window.
    private var measure: CGAffineTransform {
        CGAffineTransform(
            scaleX: picture.bounds.width / NightPicture.size.width,
            y: picture.bounds.height / NightPicture.size.height
        )
    }

    // MARK: Lights

    private func shine() {
        lit.opacity = Float(lights.glow)
        for tail in tails {
            tail.opacity = Float(lights.tail)
        }
        for (index, tower) in NightPicture.towers.enumerated() {
            // Whole rows only: a window is lit or it is not.
            let rows = (lights.towers[index] * Double(tower.rows)).rounded()
            let height = min(tower.frame.height, rows * NightPicture.Tower.pitch)
            let shown = CGRect(
                x: tower.frame.minX, y: tower.frame.maxY - height, width: tower.frame.width, height: height
            ).applying(measure)
            towers[index].frame = shown
            let whole = tower.frame.applying(measure)
            towers[index].sublayers?.first?.frame = CGRect(
                x: 0, y: shown.height - whole.height, width: whole.width, height: whole.height
            )
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopClock() } else { startClock() }
    }

    private func startClock() {
        guard window != nil else { return }
        guard moves else {
            stopClock()
            lights = .steady
            return CALayer.still { shine() }
        }
        guard timer == nil else { return }
        lastTick = 0
        let clock = Timer(
            timeInterval: Self.interval,
            target: self,
            selector: #selector(tick),
            userInfo: nil,
            repeats: true
        )
        clock.tolerance = Self.interval * 0.25
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
    }

    private func stopClock() {
        timer?.invalidate()
        timer = nil
    }

    @objc private func tick() {
        guard window?.occlusionState.contains(.visible) == true else { return }
        let now = CACurrentMediaTime()
        let elapsed = lastTick > 0 ? now - lastTick : Self.interval
        lastTick = now
        let before = lights
        lights.step(spectrum: isListening ? sample() : [], elapsed: elapsed)
        if lights != before { CALayer.still { shine() } }
        if !isListening, lights.isOut { stopClock() }
    }

    // MARK: Pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self
        ))
    }

    override func mouseMoved(with _: NSEvent) {
        onPointer(.moved)
    }

    override func mouseEntered(with _: NSEvent) {
        onPointer(.moved)
    }

    override func mouseExited(with _: NSEvent) {
        onPointer(.left)
    }

    /// The picture is scenery: whatever is clicked on it belongs to the views above.
    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }
}
