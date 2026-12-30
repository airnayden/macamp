// PlayingBars — the small moving bars on the song that is playing.
//
// Core Animation on purpose, NOT a SwiftUI symbol effect: `.symbolEffect` draws the sign
// again inside the app for every frame, which took a quarter of a core for as long as a
// song played. These bars are handed over once and the system moves them by itself.
import AppKit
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

    private struct Host: NSViewRepresentable {
        let color: Color
        let isMoving: Bool

        func makeNSView(context _: Context) -> PlayingBarsNSView {
            PlayingBarsNSView()
        }

        func updateNSView(_ view: PlayingBarsNSView, context _: Context) {
            view.color = NSColor(color)
            view.isMoving = isMoving
        }
    }
}

final class PlayingBarsNSView: NSView {
    /// How tall each bar stands, out of 1, at rest and on its way.
    static let heights: [[CGFloat]] = [
        [0.45, 0.8, 0.35, 0.6],
        [0.8, 0.4, 1, 0.55],
        [1, 0.55, 0.75, 0.3],
        [0.6, 1, 0.45, 0.85],
        [0.35, 0.6, 0.9, 0.4],
    ]

    var color: NSColor = .white {
        didSet {
            guard color != oldValue else { return }
            withoutFades { bars.forEach { $0.backgroundColor = color.cgColor } }
        }
    }

    var isMoving = false {
        didSet {
            if isMoving != oldValue { move() }
        }
    }

    private let bars = heights.map { _ in CALayer() }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for bar in bars {
            bar.backgroundColor = color.cgColor
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// The bars lie on a button, which takes the click.
    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        let step = bounds.width / CGFloat(bars.count)
        let width = (step * 0.62).rounded()
        withoutFades {
            for (index, bar) in bars.enumerated() {
                bar.bounds = CGRect(x: 0, y: 0, width: width, height: bounds.height * Self.heights[index][0])
                bar.position = CGPoint(x: step * (CGFloat(index) + 0.5), y: bounds.midY)
                bar.cornerRadius = width / 2
            }
        }
        move()
    }

    /// A layer that leaves its window loses its movement.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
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

    private func withoutFades(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
