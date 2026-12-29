import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// The next few songs at the foot of the right panel, whichever way they got there.
struct PanelUpNext: View {
    /// How many there is room for.
    let count: Int

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var upcoming: [TrackRef] = []

    private static let most = 3

    var body: some View {
        let queued = Array(environment.queue.manualEntries.prefix(count))
        let rest = Array(upcoming.prefix(count - queued.count))
        VStack(alignment: .leading, spacing: 0) {
            tokens.hifi.veil.resolve(scheme).opacity(0.13)
                .frame(height: 1)
                .padding(.horizontal, PanelMetrics.inset)
            HStack {
                PanelHeading(NowPlayingStrings.upNext)
                Spacer()
                Button { nav.sidebar = .fixed(.queue) } label: {
                    Text(RightPanelStrings.editQueue)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .accessibilityIdentifier("rightPanel.editQueue")
            }
            .padding(.horizontal, PanelMetrics.inset)
            .padding(.top, 6)
            VStack(spacing: 0) {
                ForEach(Array(queued.enumerated()), id: \.element.id) { index, song in
                    UpNextRow(
                        song: song,
                        isQueued: true,
                        isShort: true,
                        onPlay: { environment.queue.playManual(at: index) },
                        onRemove: { environment.queue.removeManual(at: index) }
                    )
                }
                ForEach(rest) { song in
                    UpNextRow(
                        song: song,
                        isQueued: false,
                        isShort: true,
                        onPlay: { environment.queue.play(song) },
                        onRemove: nil
                    )
                }
            }
            .padding(.horizontal, PanelMetrics.inset - 8)
            if queued.isEmpty, rest.isEmpty {
                Text(environment.player.repeatMode == .one ? NowPlayingStrings.repeatsSong : NowPlayingStrings
                    .nothingNext)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PanelMetrics.inset)
                    .padding(.vertical, 6)
            }
        }
        .padding(.bottom, 12)
        .task(id: UpNextList.Key(environment)) {
            environment.queue.refresh()
            upcoming = environment.queue.upcoming(limit: Self.most)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rightPanel.upNext")
    }
}
