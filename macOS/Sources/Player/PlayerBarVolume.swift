// PlayerBarVolume — the volume knob at the trailing end of the player bar.
//
// Drag it, scroll over it, or double-click it for silence and back. The arrow keys still
// change the same volume, and the knob follows them.
import AppKit
import DesignSystem
import SwiftUI

struct PlayerBarVolume: View {
    let diameter: CGFloat

    @Environment(AppEnvironment.self) private var environment

    /// What a second double-click brings back.
    @State private var volumeBeforeMute: Float = 1

    var body: some View {
        HiFiKnob(value: volume, label: DesignSystemStrings.volumeLabel, diameter: diameter)
            .overlay { ScrollWheelCatcher(onScroll: turn).accessibilityHidden(true) }
            .simultaneousGesture(TapGesture(count: 2).onEnded(toggleMute))
            .pointingHandCursor()
            .help(Text(MacAMPStrings.volumeHelp(percent: Int((environment.player.volume * 100).rounded()))))
            .accessibilityIdentifier("player.volume")
    }

    private var volume: Binding<Double> {
        Binding(
            get: { Double(environment.player.volume) },
            set: { environment.player.setVolume(Float($0)) }
        )
    }

    private func turn(by amount: Double) {
        let current = Double(environment.player.volume)
        environment.player.setVolume(Float(min(1, max(0, current + amount))))
    }

    private func toggleMute() {
        let current = environment.player.volume
        if current > 0 {
            volumeBeforeMute = current
            environment.player.setVolume(0)
        } else {
            environment.player.setVolume(volumeBeforeMute)
        }
    }
}

/// Reports the scroll wheel and lets every other event through to the view below.
///
/// AppKit, because SwiftUI has no scroll gesture. It answers `hitTest` for scroll events
/// only, so the knob keeps its own drag, double-click and pointer.
private struct ScrollWheelCatcher: NSViewRepresentable {
    /// Called with the change in volume, positive for louder.
    let onScroll: (Double) -> Void

    func makeNSView(context _: Context) -> CatcherView {
        CatcherView()
    }

    func updateNSView(_ view: CatcherView, context _: Context) {
        view.onScroll = onScroll
    }

    final class CatcherView: NSView {
        var onScroll: ((Double) -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard NSApp.currentEvent?.type == .scrollWheel else { return nil }
            return super.hitTest(point)
        }

        override func scrollWheel(with event: NSEvent) {
            // Fingers or wheel upwards is louder, whichever way the content scrolls.
            let direction: Double = event.isDirectionInvertedFromDevice ? -1 : 1
            let step = event.hasPreciseScrollingDeltas ? 1.0 / 300 : 0.03
            let amount = Double(event.scrollingDeltaY) * direction * step
            if amount != 0 { onScroll?(amount) }
        }
    }
}
