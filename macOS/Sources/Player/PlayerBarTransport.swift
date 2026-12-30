// PlayerBarTransport — previous, play / pause, next. In the player bar and in the little
// player in the menu bar.
//
// Stateless: it reads and drives `environment.player` only, so it re-renders when
// playback starts or stops and never on the 0.5 s progress ticker. Shuffle, repeat and
// karaoke live on the other side of the display, in `PlayerBarExtras`.
import DesignSystem
import SwiftUI

struct PlayerBarTransport: View {
    let skipKeyWidth: CGFloat
    let playKeyWidth: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(PlayIntent.self) private var playIntent

    var body: some View {
        HStack(spacing: PlayerBarLayout.keyGap) {
            key(
                "backward.end.fill",
                label: DesignSystemStrings.transportPrevious,
                help: MacAMPStrings.helpPrevious,
                action: environment.player.previous
            )
            playKey
            key(
                "forward.end.fill",
                label: DesignSystemStrings.transportNext,
                help: MacAMPStrings.helpNext,
                action: environment.player.next
            )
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
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 20, weight: .semibold))
        }
        .buttonStyle(HiFiKeyStyle(
            tone: .live,
            width: playKeyWidth,
            height: PlayerBarLayout.transportKeyHeight
        ))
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
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
        }
        .buttonStyle(HiFiKeyStyle(width: skipKeyWidth, height: PlayerBarLayout.transportKeyHeight))
        .pointingHandCursor()
        .help(Text(help))
        .accessibilityLabel(Text(label))
    }
}
