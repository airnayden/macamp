// TubeGlowView — the light in the amplifier's tubes.
//
// Every lit tube is a picture laid over the cold one; a frame of music changes only how much
// of it shows. A heated wire is slow: it follows the music gently, and takes a few seconds to
// go out once nothing plays. Then the clock stops.
import DesignSystem
import QuartzCore
import SwiftUI
import ViewModels

struct TubeGlowView: StageHost {
    /// Whether the light goes with the music, or stays even.
    let moves: Bool

    @Environment(AppEnvironment.self) private var environment

    func makeStage() -> TubeGlowStage {
        let view = TubeGlowStage()
        let visualizer = environment.visualizer
        view.sample = { visualizer.sample() }
        return view
    }

    func updateStage(_ view: TubeGlowStage) {
        view.moves = moves
        view.isListening = environment.player.isPlaying
    }
}

/// How hot the five wires are, `0...1`. The first four each follow a quarter of the spectrum,
/// the small one all of it.
struct TubeHeat: Equatable {
    static let count = 5
    /// What is left of the light with the power on and nothing playing.
    static let standby = 0.1

    private(set) var values = [Double](repeating: standby, count: count)

    var isOut: Bool {
        values.allSatisfy { $0 <= Self.standby + 0.004 }
    }

    /// - Parameter spectrum: `nil` with nothing playing, empty for an even light.
    mutating func step(spectrum: [Float]?, elapsed: Double) {
        guard elapsed.isFinite, elapsed > 0 else { return }
        for index in values.indices {
            let target = Self.target(index, spectrum)
            // Warms up faster than it cools down.
            let time = target > values[index] ? 0.16 : spectrum == nil ? 0.9 : 0.45
            values[index] += (target - values[index]) * (1 - exp(-min(elapsed, 0.25) / time))
        }
    }

    private static func target(_ index: Int, _ spectrum: [Float]?) -> Double {
        guard let spectrum else { return standby }
        guard spectrum.count >= 4 else { return 0.85 }
        let quarter = spectrum.count / 4
        let part = index < 4 ? spectrum[(index * quarter) ..< ((index + 1) * quarter)] : spectrum[...]
        let loudest = part.reduce(Float(0)) { max($0, $1.isFinite ? $1 : 0) }
        return 0.45 + 0.55 * Double(min(1, loudest))
    }
}

final class TubeGlowStage: StageView {
    private let lights = Amplifier.glowPlaces.map { _ in CALayer() }
    private var heat = TubeHeat()

    var sample: () -> [Float] = { [] }

    var isListening = false {
        didSet { if oldValue != isListening { startClock() } }
    }

    var moves = true {
        didSet { if oldValue != moves { startClock() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        stage.masksToBounds = false
        for (index, light) in lights.enumerated() {
            light.contents = LayerDrawing.picture(named: index < 4 ? "TubeGlow" : "TubeGlowSmall")
            light.contentsGravity = .resize
            stage.addSublayer(light)
        }
        CALayer.still { shine() }
    }

    override func arrange() {
        let unit = bounds.width / Amplifier.size.width
        for (light, place) in zip(lights, Amplifier.glowPlaces) {
            light.frame = place.applying(CGAffineTransform(scaleX: unit, y: unit))
        }
    }

    override func wake() {
        startClock()
    }

    private func shine() {
        for (light, value) in zip(lights, heat.values) {
            light.opacity = Float(value)
        }
    }

    override func tick(elapsed: Double) {
        let before = heat
        heat.step(spectrum: isListening ? (moves ? sample() : []) : nil, elapsed: elapsed)
        CALayer.still { shine() }
        if !isListening, heat.isOut { stopClock() }
        // An even light has nothing more to do once it is reached.
        if isListening, !moves, zip(before.values, heat.values).allSatisfy({ abs($0 - $1) < 0.0005 }) { stopClock() }
    }
}
