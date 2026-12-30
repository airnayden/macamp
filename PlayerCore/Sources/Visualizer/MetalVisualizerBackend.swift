import CoreGraphics
import Foundation
#if canImport(MetalKit)
    import MetalKit
#endif

// MARK: - VisualizerLook

/// How the visualizer is drawn.
public enum VisualizerLook: Sendable, Equatable {
    /// One colour on a solid ground.
    case classic
    /// Only its lights, on nothing, from the second colour at the foot to the first at the
    /// top: for a view that something shines through.
    case stage

    var isStage: Bool {
        self == .stage
    }
}

// MARK: - PeakHold

/// The highest each bar has been: it stays there for a moment, then falls faster and faster.
struct PeakHold {
    private struct Mark {
        var level: Float = 0
        var rest: Float = 0
        var speed: Float = 0
    }

    private static let hold: Float = 0.42
    private static let gravity: Float = 1.5

    private var marks: [Mark] = []

    mutating func step(_ bars: [Float], elapsed: Float) -> [Float] {
        if marks.count != bars.count { marks = Array(repeating: Mark(), count: bars.count) }
        for (index, bar) in bars.enumerated() {
            var mark = marks[index]
            if bar >= mark.level {
                mark = Mark(level: bar, rest: Self.hold)
            } else if mark.rest > 0 {
                mark.rest -= elapsed
            } else {
                mark.speed += Self.gravity * elapsed
                mark.level = max(bar, mark.level - mark.speed * elapsed)
            }
            marks[index] = mark
        }
        return marks.map(\.level)
    }
}

// MARK: - VisualizerCore

/// The GPU-free heart of every backend: it owns the deterministic render clock
/// and turns a pulled spectrum/waveform into a ``VisualizerFrameState``.
///
/// Kept as a value type so both the live Metal backend and the headless test
/// backend share identical frame-building logic with zero duplication.
struct VisualizerCore {
    var mode: VisualizerMode = .bars
    var seed: UInt64 = 0
    var motionEnabled = true
    var config = VisualizerConfig()
    var look: VisualizerLook = .classic
    /// The second colour of the stage look.
    var accentLow = SIMD4<Float>(0, 0, 0, 0)

    private(set) var time: Float = 0
    private(set) var frameCount: UInt64 = 0
    private(set) var lastSpectrumBandCount = 0

    private let frameInterval: Float = 1.0 / 60.0

    /// This core's OWN envelope. Every on-screen consumer keeps a private
    /// instance — the compact player-bar spectrum runs a second one on its own
    /// 30 fps cadence — so neither can bleed decay state into the other.
    private var ballistics = SpectrumBallistics()
    private var peakHold = PeakHold()

    /// Advances the clock by one frame, PULLS the latest analysis from `source`,
    /// envelopes it, and builds the frame state for the current mode.
    ///
    /// The DSP layer ships raw, unsmoothed bands, so the attack/release lives
    /// here in the consumer (PlayerCore README §5).
    mutating func tick(
        pulling source: SpectrumSource,
        accent: SIMD4<Float>,
        background: SIMD4<Float>
    ) -> VisualizerFrameState {
        time += frameInterval
        frameCount += 1
        let pulled = source.latestSpectrum()
        lastSpectrumBandCount = pulled.count
        let spectrum = ballistics.step(new: pulled, elapsed: Double(frameInterval))
        let inputs = FrameInputs(
            spectrum: spectrum,
            waveform: source.latestWaveform(),
            time: time,
            seed: seed,
            motionEnabled: motionEnabled
        )
        var frame = VisualizerFrameState.make(
            mode: mode,
            inputs: inputs,
            config: config,
            accent: accent,
            background: background
        )
        if look.isStage { dress(&frame, spectrum: spectrum) }
        return frame
    }

    /// What only the stage look needs. Its sparks are as bright as the sound beneath them, so
    /// they want the bars too.
    private mutating func dress(_ frame: inout VisualizerFrameState, spectrum: [Float]) {
        frame.accentLow = accentLow
        if mode == .particles {
            frame.bars = VisualizerFrameState.mapBandsToBars(spectrum, barCount: config.barCount)
        }
        if mode == .bars { frame.peaks = peakHold.step(frame.bars, elapsed: frameInterval) }
    }

    /// GPU-free snapshot for observation/testing.
    func stats(isRendering: Bool) -> VisualizerRenderStats {
        VisualizerRenderStats(
            frameCount: frameCount,
            lastSpectrumBandCount: lastSpectrumBandCount,
            isRendering: isRendering,
            mode: mode
        )
    }
}

// MARK: - HeadlessVisualizerBackend

/// CPU-only ``VisualizerBackend`` for logic tests and offline use: it ticks the
/// ``VisualizerCore`` and exposes the last built frame, never touching a GPU.
public final class HeadlessVisualizerBackend: VisualizerBackend {
    public var mode: VisualizerMode {
        get { core.mode }
        set { core.mode = newValue }
    }

    public var seed: UInt64 {
        get { core.seed }
        set { core.seed = newValue }
    }

    public private(set) var isRendering = false

    public var stats: VisualizerRenderStats {
        core.stats(isRendering: isRendering)
    }

    /// The most recent frame built by ``tick()`` — for assertions in tests.
    private(set) var lastFrame: VisualizerFrameState?

    private var core = VisualizerCore()
    private let source: SpectrumSource
    private let accent: SIMD4<Float>
    private let background: SIMD4<Float>

    public init(
        source: SpectrumSource,
        seed: UInt64 = 0,
        motionEnabled: Bool = true,
        accent: SIMD4<Float> = SIMD4<Float>(0.2, 0.8, 1.0, 1.0),
        background: SIMD4<Float> = SIMD4<Float>(0.02, 0.02, 0.05, 1.0)
    ) {
        self.source = source
        self.accent = accent
        self.background = background
        core.seed = seed
        core.motionEnabled = motionEnabled
    }

    public func start() {
        isRendering = true
    }

    public func stop() {
        isRendering = false
    }

    public func setSize(_: CGSize) {}

    @discardableResult
    public func tick() -> VisualizerRenderStats {
        lastFrame = core.tick(pulling: source, accent: accent, background: background)
        return stats
    }
}

#if canImport(MetalKit)

    // MARK: - MetalVisualizerBackend

    /// Live `MTKView` backend. Pulls a fresh frame each `draw(in:)` and submits
    /// it through the reusable ``MetalRenderer``.
    ///
    /// `MTKViewDelegate`'s methods are `@MainActor` in the SDK, so only those
    /// witnesses (and ``attach(to:)``) are main-actor isolated; the
    /// ``VisualizerBackend`` requirements stay non-isolated. In the classic look the
    /// view is forced to `rgba8Unorm` so the live and offline pipelines share one format.
    public final class MetalVisualizerBackend: NSObject, MTKViewDelegate, VisualizerBackend {
        public var mode: VisualizerMode {
            get { core.mode }
            set { core.mode = newValue }
        }

        public var seed: UInt64 {
            get { core.seed }
            set { core.seed = newValue }
        }

        public private(set) var isRendering = false

        public var stats: VisualizerRenderStats {
            core.stats(isRendering: isRendering)
        }

        /// Reduce-motion gate; forwarded into the renderer's uniforms each draw.
        public var motionEnabled = true {
            didSet { core.motionEnabled = motionEnabled }
        }

        private var core = VisualizerCore()
        private let source: SpectrumSource
        private var accent: SIMD4<Float>
        private let background: SIMD4<Float>
        private let look: VisualizerLook
        private var renderer: MetalRenderer?
        private var drawableSize = CGSize(width: 1, height: 1)

        public init(
            source: SpectrumSource,
            accent: SIMD4<Float> = SIMD4<Float>(0.2, 0.8, 1.0, 1.0),
            background: SIMD4<Float> = SIMD4<Float>(0.02, 0.02, 0.05, 1.0),
            look: VisualizerLook = .classic
        ) {
            self.source = source
            self.accent = accent
            self.background = background
            self.look = look
            super.init()
            core.look = look
        }

        /// The two colours of the stage look. They may change with every song.
        public func setColors(high: SIMD4<Float>, low: SIMD4<Float>) {
            accent = high
            core.accentLow = low
        }

        /// Binds a GPU renderer to `view` and installs self as its delegate.
        @MainActor
        public func attach(to view: MTKView) {
            guard let device = view.device ?? MTLCreateSystemDefaultDevice() else { return }
            view.device = device
            view.colorPixelFormat = look.isStage ? .bgra8Unorm : .rgba8Unorm
            view.delegate = self
            drawableSize = view.drawableSize
            renderer = MetalRenderer(device: device, pixelFormat: view.colorPixelFormat, look: look)
        }

        public func start() {
            isRendering = true
        }

        public func stop() {
            isRendering = false
        }

        public func setSize(_ size: CGSize) {
            drawableSize = size
        }

        @discardableResult
        public func tick() -> VisualizerRenderStats {
            _ = core.tick(pulling: source, accent: accent, background: background)
            return stats
        }

        // MARK: MTKViewDelegate

        @MainActor
        public func mtkView(_: MTKView, drawableSizeWillChange size: CGSize) {
            drawableSize = size
        }

        @MainActor
        public func draw(in view: MTKView) {
            guard isRendering, let renderer else { return }
            guard let descriptor = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable
            else { return }
            renderer.motionEnabled = motionEnabled
            renderer.scale = Float(drawableSize.width / max(1, view.bounds.width))
            let frame = core.tick(pulling: source, accent: accent, background: background)
            renderer.renderLive(
                frame,
                mode: core.mode,
                descriptor: descriptor,
                drawable: drawable,
                size: drawableSize
            )
        }
    }

#endif
