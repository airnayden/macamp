// TransportTube — back, play / pause and on, in one long lit tube. In the strip and the player.
import DesignSystem
import SwiftUI

struct TransportTube: View {
    /// `nil` takes all the width there is.
    var width: CGFloat?
    let height: CGFloat
    var hasPrevious = true

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isPlaying = environment.player.isPlaying
        HStack(spacing: 0) {
            if hasPrevious {
                key("backward.end", DesignSystemStrings.transportPrevious, environment.player.previous)
            }
            Button(action: environment.player.togglePlayPause) {
                if tokens.look == .tube {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(.system(size: height * 0.42))
                } else {
                    BentSign(isPause: isPlaying)
                        .stroke(style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                        .frame(width: height * 0.36, height: height * 0.43)
                }
            }
            .buttonStyle(HiFiTubeKeyStyle(isLit: true))
            .accessibilityLabel(
                Text(isPlaying ? DesignSystemStrings.transportPause : DesignSystemStrings.transportPlay)
            )
            .accessibilityIdentifier("player.playPause")
            key("forward.end", DesignSystemStrings.transportNext, environment.player.next)
        }
        .padding(.horizontal, HiFiTube.endWidth(in: tokens.look))
        .frame(width: width, height: height)
        .background {
            // Turned down while nothing plays.
            HiFiTube(isLit: true, isBright: isPlaying)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: isPlaying)
        }
        .disabled(environment.player.currentTrack == nil)
    }

    /// Bent out of one line like the neon around them, or cut out of brass.
    private func key(
        _ icon: String,
        _ name: LocalizedStringResource,
        _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: tokens.look == .tube ? icon + ".fill" : icon)
                .font(.system(size: max(17, height * 0.29), weight: .medium))
        }
        .buttonStyle(HiFiTubeKeyStyle())
        .accessibilityLabel(Text(name))
    }
}
