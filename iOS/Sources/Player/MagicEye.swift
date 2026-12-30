// MagicEye — the green eye of old radios, in its brass ring. It closes as the music gets louder.
import DesignSystem
import QuartzCore
import SwiftUI
import ViewModels
import Visualizer

struct MagicEye: View {
    let size: CGFloat

    var body: some View {
        EyeLight()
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
            .accessibilityHidden(true)
    }
}

private struct EyeLight: StageHost {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeStage() -> EyeStage {
        let view = EyeStage()
        let visualizer = environment.visualizer
        view.sample = { visualizer.sample() }
        return view
    }

    func updateStage(_ view: EyeStage) {
        view.isListening = environment.player.isPlaying && settings.showVisualizer && !reduceMotion
        view.isLit = environment.player.isPlaying
    }
}

private final class EyeStage: StageView {
    var sample: () -> [Float] = { [] }

    var isListening = false {
        didSet { if oldValue != isListening { wake() } }
    }

    var isLit = false {
        didSet { if oldValue != isLit { arrangeSoon() } }
    }

    private let eye = CALayer()
    private var loudness = 0.0
    private var shown = -1.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        stage.addSublayer(eye)
    }

    override func arrange() {
        eye.frame = bounds
        paint()
    }

    override func wake() {
        if isListening { startClock() }
    }

    override func tick(elapsed: Double) {
        let heard = isListening ? Double(sample().max() ?? 0) : 0
        // Quick to close, slower to open, like the real one.
        let speed = heard > loudness ? 16.0 : 5.0
        loudness += (min(1, heard) - loudness) * min(1, elapsed * speed)
        if !isListening, loudness < 0.01 {
            loudness = 0
            stopClock()
        }
        // A change nobody can see is not worth a new picture.
        if abs(loudness - shown) > 0.012 || loudness == 0 { CALayer.still { paint() } }
    }

    private func paint() {
        guard bounds.width > 1 else { return }
        shown = loudness
        eye.contentsScale = pixelScale
        eye.contents = LayerDrawing.image(size: bounds.size, scale: pixelScale) { context in
            MagicEyePicture.draw(in: context, bounds: bounds, loudness: loudness, isLit: isLit)
        }
    }
}
