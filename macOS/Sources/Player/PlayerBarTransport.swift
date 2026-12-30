// PlayerBarTransport — previous, play / pause and next in one long lit tube. In the player
// bar and in the little player in the menu bar.
//
// Stateless: it reads and drives `environment.player` only, so it re-renders when
// playback starts or stops and never on the 0.5 s progress ticker. Shuffle, repeat and
// karaoke live on the other side of the display, in `PlayerBarExtras`.
import DesignSystem
import SwiftUI

struct PlayerBarTransport: View {
    let width: CGFloat
    let height: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(PlayIntent.self) private var playIntent
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            key(
                icon("backward.end"),
                label: DesignSystemStrings.transportPrevious,
                help: MacAMPStrings.helpPrevious,
                action: environment.player.previous
            )
            playKey
            key(
                icon("forward.end"),
                label: DesignSystemStrings.transportNext,
                help: MacAMPStrings.helpNext,
                action: environment.player.next
            )
        }
        .padding(.horizontal, HiFiTube.endWidth(in: tokens.look))
        .frame(width: width, height: height)
        .background {
            // Turned down while nothing plays.
            HiFiTube(isLit: true, isBright: environment.player.isPlaying)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: environment.player.isPlaying)
        }
    }

    private var playKey: some View {
        let isPlaying = environment.player.isPlaying
        return Button {
            if environment.player.currentTrack == nil {
                playIntent.requestIdlePlay()
            } else {
                environment.player.togglePlayPause()
            }
        } label: {
            if tokens.look == .tube {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(.system(size: height * 0.42))
            } else {
                BentSign(isPause: isPlaying)
                    .stroke(style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                    .frame(width: height * 0.4, height: height * 0.48)
            }
        }
        .buttonStyle(HiFiTubeKeyStyle(isLit: true))
        .pointingHandCursor()
        .help(Text(isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.helpPlay))
        .accessibilityLabel(Text(isPlaying ? DesignSystemStrings.transportPause : DesignSystemStrings.transportPlay))
        .accessibilityIdentifier("player.playPause")
    }

    private func key(
        _ icon: String,
        label: LocalizedStringResource,
        help: LocalizedStringResource,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: height * 0.29, weight: .medium))
        }
        .buttonStyle(HiFiTubeKeyStyle())
        .pointingHandCursor()
        .help(Text(help))
        .accessibilityLabel(Text(label))
    }

    /// Bent out of one line like the neon around them, or cut out of brass.
    private func icon(_ name: String) -> String {
        tokens.look == .tube ? name + ".fill" : name
    }
}
