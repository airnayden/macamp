// StageView — a plain view of layers, the same on the Mac and on the iPhone.
//
// The moving pictures of both apps (the reels, the needles, the city, the tubes) are layers
// that a clock turns or fades, thirty times a second at most. AppKit and UIKit differ only in
// how such a view hears about its size, its window and its screen; that difference is kept
// here, so everything built on it is written once.
//
// A tick never lays the window out again (see `InlineSpectrumNSView` for what that costs),
// and there are none while nobody can see the view.
import QuartzCore
import SwiftUI

#if canImport(AppKit)
    import AppKit

    typealias StagePlatformView = NSView
#else
    import UIKit

    typealias StagePlatformView = UIView
#endif

class StageView: StagePlatformView {
    static let interval = 1.0 / 30.0

    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0

    // MARK: For the views built on it

    /// Puts every layer in its place. Called without animation, whenever the size changes.
    func arrange() {}

    /// Starts the clock if there is anything to show. Called when the view comes on screen.
    func wake() {}

    /// Another `elapsed` seconds have gone by.
    func tick(elapsed _: Double) {}

    // MARK: Clock

    func startClock() {
        guard timer == nil, window != nil else { return }
        lastTick = 0
        let clock = Timer(
            timeInterval: Self.interval,
            target: self,
            selector: #selector(clockTicked),
            userInfo: nil,
            repeats: true
        )
        clock.tolerance = Self.interval * 0.25
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
    }

    func stopClock() {
        timer?.invalidate()
        timer = nil
    }

    /// It is in no window any more. For what moves without the clock.
    func rest() {}

    private func leave() {
        stopClock()
        rest()
    }

    @objc private func clockTicked() {
        guard isOnScreen else { return }
        let now = CACurrentMediaTime()
        let elapsed = lastTick > 0 ? now - lastTick : Self.interval
        lastTick = now
        tick(elapsed: elapsed)
    }

    // MARK: What the two systems call it

    #if canImport(AppKit)
        override init(frame: CGRect) {
            super.init(frame: frame)
            wantsLayer = true
            setAccessibilityElement(false)
        }

        /// The layer the pictures are put on. There is one as soon as `wantsLayer` is set.
        var stage: CALayer {
            layer ?? CALayer()
        }

        var pixelScale: CGFloat {
            window?.backingScaleFactor ?? 2
        }

        private var isOnScreen: Bool {
            window?.occlusionState.contains(.visible) == true
        }

        func arrangeSoon() {
            needsLayout = true
        }

        override var isFlipped: Bool {
            true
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
            if window == nil { leave() } else { wake() }
        }

        /// It is scenery: whatever is clicked on it belongs to the views above.
        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }
    #else
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            // Music goes on playing in the background, and so would the clock.
            let center = NotificationCenter.default
            center.addObserver(
                self, selector: #selector(leftScreen), name: UIApplication.didEnterBackgroundNotification, object: nil
            )
            center.addObserver(
                self, selector: #selector(cameBack), name: UIApplication.willEnterForegroundNotification, object: nil
            )
        }

        var stage: CALayer {
            layer
        }

        var pixelScale: CGFloat {
            traitCollection.displayScale > 0 ? traitCollection.displayScale : 2
        }

        private var isOnScreen: Bool {
            window != nil
        }

        func arrangeSoon() {
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            CALayer.still { arrange() }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { leave() } else { wake() }
        }

        @objc private func leftScreen() {
            stopClock()
        }

        @objc private func cameBack() {
            if window != nil { wake() }
        }
    #endif

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }
}

// MARK: - In SwiftUI

// Puts a ``StageView`` into SwiftUI on either system.
#if canImport(AppKit)
    protocol StageHost: NSViewRepresentable where NSViewType == Stage {
        associatedtype Stage: StageView
        func makeStage() -> Stage
        func updateStage(_ view: Stage)
    }

    extension StageHost {
        func makeNSView(context _: Context) -> Stage {
            makeStage()
        }

        func updateNSView(_ view: Stage, context _: Context) {
            updateStage(view)
        }
    }
#else
    protocol StageHost: UIViewRepresentable where UIViewType == Stage {
        associatedtype Stage: StageView
        func makeStage() -> Stage
        func updateStage(_ view: Stage)
    }

    extension StageHost {
        func makeUIView(context _: Context) -> Stage {
            makeStage()
        }

        func updateUIView(_ view: Stage, context _: Context) {
            updateStage(view)
        }
    }
#endif
