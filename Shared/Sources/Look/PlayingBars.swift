// PlayingBars — the small moving bars on the song that is playing.
//
// Core Animation on purpose, NOT a SwiftUI symbol effect: `.symbolEffect` draws the sign
// again inside the app for every frame, which took a quarter of a core for as long as a
// song played. These bars are handed over once and the system moves them by itself.
import QuartzCore
import SwiftUI

struct PlayingBars: View {
    let color: Color
    let isMoving: Bool
    var size = CGSize(width: 17, height: 14)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Host(color: color, isMoving: isMoving && !reduceMotion)
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(Text(MacAMPStrings.nowPlayingIndicator))
    }

    private struct Host: StageHost {
        let color: Color
        let isMoving: Bool

        @Environment(\.self) private var environment

        func makeStage() -> PlayingBarsStage {
            PlayingBarsStage()
        }

        func updateStage(_ view: PlayingBarsStage) {
            view.color = color.resolve(in: environment).cgColor
            view.isMoving = isMoving
        }
    }
}

final class PlayingBarsStage: StageView {
    /// How tall each bar stands, out of 1, at rest and on its way.
    static let heights: [[CGFloat]] = [
        [0.45, 0.8, 0.35, 0.6],
        [0.8, 0.4, 1, 0.55],
        [1, 0.55, 0.75, 0.3],
        [0.6, 1, 0.45, 0.85],
        [0.35, 0.6, 0.9, 0.4],
    ]

    var color = CGColor(gray: 1, alpha: 1) {
        didSet {
            guard color != oldValue else { return }
            CALayer.still { bars.forEach { $0.backgroundColor = color } }
        }
    }

    var isMoving = false {
        didSet {
            if isMoving != oldValue { move() }
        }
    }

    private let bars = heights.map { _ in CALayer() }

    override init(frame: CGRect) {
        super.init(frame: frame)
        for bar in bars {
            bar.backgroundColor = color
            stage.addSublayer(bar)
        }
    }

    override func arrange() {
        let step = bounds.width / CGFloat(bars.count)
        let width = (step * 0.62).rounded()
        for (index, bar) in bars.enumerated() {
            bar.bounds = CGRect(x: 0, y: 0, width: width, height: bounds.height * Self.heights[index][0])
            bar.position = CGPoint(x: step * (CGFloat(index) + 0.5), y: bounds.midY)
            bar.cornerRadius = width / 2
        }
        move()
    }

    /// A layer that leaves its window loses its movement, and on the iPhone also one whose app
    /// went to the background.
    override func wake() {
        move()
    }

    override func rest() {
        move()
    }

    private func move() {
        for (index, bar) in bars.enumerated() {
            guard isMoving, window != nil, bounds.height > 0 else {
                bar.removeAnimation(forKey: Self.movement)
                continue
            }
            let way = CAKeyframeAnimation(keyPath: "bounds.size.height")
            way.values = Self.heights[index].map { $0 * bounds.height }
            way.calculationMode = .cubic
            way.duration = 1.1 + Double(index) * 0.17
            way.autoreverses = true
            way.repeatCount = .infinity
            way.isRemovedOnCompletion = false
            bar.add(way, forKey: Self.movement)
        }
    }

    private static let movement = "movement"
}
