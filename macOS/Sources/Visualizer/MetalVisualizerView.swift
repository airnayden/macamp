// MetalVisualizerView — the lights of the visualizer, on a clear layer in front of the
// MacAMP picture.
//
// Wraps an `MTKView` driven by the `Visualizer` module's `MetalVisualizerBackend`. It PULLS
// spectra from the `VisualizerViewModel` on the view's own render cadence (pull-don't-push:
// nothing is pushed from the audio thread). A `VisualizerPowerController` pauses the GPU
// whenever the surface is hidden, occluded, minimized, or the app is inactive — ≈0% GPU when
// not visible.
import AppKit
import DesignSystem
import MetalKit
import SwiftUI
import ViewModels
import Visualizer

// MARK: - VisualizerMTKView

/// `MTKView` subclass that (1) refreshes the pull-based frame on the main
/// thread immediately before each delegate draw and (2) reports window
/// changes so the coordinator can (re)observe occlusion. `MTKView` is
/// `@MainActor` in the SDK, so these overrides are main-actor isolated and
/// may invoke the main-actor closures directly.
final class VisualizerMTKView: MTKView {
    var onWillDraw: (@MainActor () -> Void)?
    var onWindowChange: (@MainActor (NSWindow?) -> Void)?

    /// Whether it needs every pixel of the display. Soft light does not, and costs a quarter
    /// without them.
    var isFine = true {
        didSet { if oldValue != isFine { needsLayout = true } }
    }

    override func layout() {
        super.layout()
        let scale = isFine ? window?.backingScaleFactor ?? 2 : 1
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        if size.width >= 1, size.height >= 1, drawableSize != size { drawableSize = size }
    }

    /// Scenery: whatever is clicked on it belongs to the views above.
    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func draw() {
        onWillDraw?()
        super.draw()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange?(window)
    }
}

// MARK: - MetalVisualizerView

/// `NSViewRepresentable` bridging SwiftUI to the `MTKView`-backed renderer.
struct MetalVisualizerView: NSViewRepresentable {
    let model: VisualizerViewModel
    let mode: VisualizerMode
    let glow: CoverGlow
    let appActive: Bool
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeNSView(context: Context) -> VisualizerMTKView {
        let view = VisualizerMTKView()
        view.framebufferOnly = true
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.autoResizeDrawable = false
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.layer?.isOpaque = false
        context.coordinator.backend.attach(to: view)
        context.coordinator.bind(view: view)
        return view
    }

    func updateNSView(_ view: VisualizerMTKView, context: Context) {
        view.isFine = mode == .bars || mode == .oscilloscope
        context.coordinator.backend.setColors(high: glow.high.simd4, low: glow.low.simd4)
        context.coordinator.sync(appActive: appActive, reduceMotion: reduceMotion, mode: mode)
    }
}

// MARK: - Coordinator

extension MetalVisualizerView {
    /// Owns the backend, the power controller, and the pull bridge, and wires
    /// visibility/app-activation/reduce-motion into start/stop transitions.
    @MainActor
    final class Coordinator: NSObject, VisualizerPowerDelegate {
        let backend: MetalVisualizerBackend
        let power = VisualizerPowerController()
        let source: SnapshotSpectrumSource

        private weak var model: VisualizerViewModel?
        private weak var view: VisualizerMTKView?

        init(model: VisualizerViewModel) {
            self.model = model
            let bridge = SnapshotSpectrumSource(bandCount: model.bandCount)
            source = bridge
            backend = MetalVisualizerBackend(source: bridge, look: .stage)
            super.init()
            backend.seed = .random(in: .min ... .max)
            power.delegate = self
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }

        /// Installs the per-frame pull hook + window observation on `view`.
        func bind(view: VisualizerMTKView) {
            self.view = view
            view.onWillDraw = { [weak self] in self?.refreshFrame() }
            view.onWindowChange = { [weak self] window in self?.windowChanged(window) }
        }

        /// Mirrors SwiftUI inputs into the backend + power controller.
        func sync(appActive: Bool, reduceMotion: Bool, mode: VisualizerMode) {
            backend.mode = mode
            backend.motionEnabled = !reduceMotion
            power.reduceMotion = reduceMotion
            power.appActive = appActive
            view?.preferredFramesPerSecond = power.targetFrameRate
        }

        private func refreshFrame() {
            guard let model else { return }
            model.pull()
            source.update(spectrum: model.spectrum, waveform: model.waveform)
        }

        private func windowChanged(_ window: NSWindow?) {
            NotificationCenter.default.removeObserver(
                self,
                name: NSWindow.didChangeOcclusionStateNotification,
                object: nil
            )
            guard let window else {
                power.isVisible = false
                return
            }
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(occlusionChanged),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
            refreshVisibility()
        }

        @objc private nonisolated func occlusionChanged(_: Notification) {
            MainActor.assumeIsolated { self.refreshVisibility() }
        }

        private func refreshVisibility() {
            power.isVisible = view?.window?.occlusionState.contains(.visible) ?? false
        }

        // MARK: VisualizerPowerDelegate

        //
        // The controller is only ever mutated on the main actor, so it fires
        // these on main; `assumeIsolated` bridges the non-isolated witnesses.

        nonisolated func powerControllerDidActivate(_: VisualizerPowerController) {
            MainActor.assumeIsolated {
                model?.setVisible(true)
                backend.start()
                view?.isPaused = false
            }
        }

        nonisolated func powerControllerDidDeactivate(_: VisualizerPowerController) {
            MainActor.assumeIsolated {
                view?.isPaused = true
                backend.stop()
                model?.setVisible(false)
                source.clear()
            }
        }
    }
}
