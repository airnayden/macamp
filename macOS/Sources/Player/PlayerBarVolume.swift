// PlayerBarVolume — how loud it plays: a slider, its figure, and a key for silence.
//
// Click anywhere on the slider or drag its handle, or turn the wheel over any part of this.
// The arrow keys change the same volume, and the slider follows them.
import AppKit
import DesignSystem
import SwiftUI
import ViewModels

struct PlayerBarVolume: View {
    var body: some View {
        HStack(spacing: 9) {
            MuteKey()
            VolumeFader()
            VolumeFigure()
        }
        .modifier(VolumeWheel())
    }
}

private struct VolumeFader: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        HiFiFader(
            value: Binding(
                get: { Double(environment.player.volume) },
                set: { environment.player.setVolume(Float($0)) }
            ),
            light: .line,
            label: DesignSystemStrings.volumeLabel,
            valueText: Text(verbatim: environment.player.writtenVolume)
        )
        .pointingHandCursor()
        .help(Text(MacAMPStrings.volumeHelp(environment.player.writtenVolume)))
        .accessibilityIdentifier("player.volume")
    }
}

private struct MuteKey: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let volume = environment.player.volume
        let name = volume > 0 ? MacAMPStrings.playerMute : MacAMPStrings.playerUnmute
        Button { environment.player.toggleMute() } label: {
            Image(systemName: icon(for: volume))
                .font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(HiFiTubeKeyStyle(isLit: volume == 0))
        .frame(width: 30, height: 30)
        .pointingHandCursor()
        .help(Text(name))
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier("player.mute")
    }

    private func icon(for volume: Float) -> String {
        switch volume {
        case ...0: "speaker.slash.fill"
        case ..<0.34: "speaker.wave.1.fill"
        case ..<0.67: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }
}

private struct VolumeFigure: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(verbatim: "\(Int((environment.player.volume * 100).rounded()))")
            .font(tokens.display(14, bold: true))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .lineLimit(1)
            .frame(width: 28, alignment: .trailing)
            // The slider says it already.
            .accessibilityHidden(true)
    }
}

private extension PlayerViewModel {
    var writtenVolume: String {
        Double(volume).formatted(.percent.precision(.fractionLength(0)))
    }
}

// MARK: - The wheel

private struct VolumeWheel: ViewModifier {
    @Environment(AppEnvironment.self) private var environment

    func body(content: Content) -> some View {
        content.overlay {
            ScrollWheelCatcher { amount in
                let player = environment.player
                player.setVolume(Float((Double(player.volume) + amount).clampedToUnit))
            }
            .accessibilityHidden(true)
        }
    }
}

private extension Double {
    var clampedToUnit: Double {
        min(1, max(0, self))
    }
}

/// Reports the scroll wheel and lets every other event through to the view below.
///
/// AppKit, because SwiftUI has no scroll gesture. It answers `hitTest` for scroll events
/// only, so the slider and the key keep their own clicks, drags and pointer.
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
