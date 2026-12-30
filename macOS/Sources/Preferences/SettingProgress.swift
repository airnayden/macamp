import DesignSystem
import SwiftUI

/// A pass over the library that is under way: how far it is, the song it is at, and the
/// keys to pause or stop it.
struct SettingProgress: View {
    let title: LocalizedStringResource
    let counter: Text
    let fraction: Double
    let song: String?
    let isPaused: Bool
    /// What the UI tests find its parts by: "<prefix>Progress", "<prefix>Pause" and so on.
    let prefix: String
    let onPause: () -> Void
    let onResume: () -> Void
    let onStop: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                Text(isPaused ? EnrichmentStrings.paused : title)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Spacer(minLength: 0)
                counter
                    .monospacedDigit()
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            SegmentBar(fraction: fraction)
                .accessibilityIdentifier("\(prefix)Progress")
            BesideOrBelow {
                Text(verbatim: song ?? " ")
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    if isPaused {
                        MetalButton(EnrichmentStrings.resume, icon: "play.fill", action: onResume)
                            .accessibilityIdentifier("\(prefix)Resume")
                    } else {
                        MetalButton(EnrichmentStrings.pause, icon: "pause.fill", action: onPause)
                            .accessibilityIdentifier("\(prefix)Pause")
                    }
                    MetalButton(EnrichmentStrings.stop, icon: "stop.fill", action: onStop)
                        .accessibilityIdentifier("\(prefix)Stop")
                }
            }
        }
        .font(.system(size: 12.5, weight: .medium))
    }
}
