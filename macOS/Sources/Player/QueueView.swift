// QueueView — the songs the listener put in the queue, to be put in another order or taken
// out, and what the player goes on to once they are through.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct QueueView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var upcoming: [TrackRef] = []

    private static let limit = 50
    private static let edge: CGFloat = 10

    var body: some View {
        let queued = environment.queue.manualEntries
        VStack(spacing: 0) {
            header(queued)
            if queued.isEmpty, upcoming.isEmpty, environment.player.repeatMode != .one {
                EmptyScreen(
                    icon: LibrarySection.queue.systemImage,
                    title: MacAMPStrings.queueEmptyTitle,
                    message: MacAMPStrings.queueEmptyMessage
                )
            } else {
                list(queued)
            }
        }
        .task(id: UpNextList.Key(environment)) {
            environment.queue.refresh()
            upcoming = environment.queue.upcoming(limit: Self.limit)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("queue.view")
    }

    private func header(_ queued: [TrackRef]) -> some View {
        ScreenHeader(
            title: String(localized: LibrarySection.queue.label),
            detail: queued.isEmpty ? nil : SongListStrings.summary(
                count: queued.count,
                seconds: queued.reduce(0) { $0 + ($1.duration ?? 0) }
            ),
            shortDetail: queued.isEmpty ? nil : SongListStrings.count(queued.count)
        ) {
            EmptyView()
        } buttons: {
            if !queued.isEmpty {
                HeaderButton(icon: "trash", title: MacAMPStrings.queueClear) { environment.queue.clearManual() }
                    .accessibilityIdentifier("queue.clearButton")
            }
            RightPanelButton()
        }
    }

    private func list(_ queued: [TrackRef]) -> some View {
        List {
            Group {
                if queued.isEmpty {
                    CardNote(MacAMPStrings.queueEmptyMessage)
                } else {
                    ForEach(Array(queued.enumerated()), id: \.element.id) { index, song in
                        slice(index, of: queued.count) {
                            UpNextRow(
                                song: song,
                                isQueued: true,
                                onPlay: { environment.queue.playManual(at: index) },
                                onRemove: { environment.queue.removeManual(at: index) }
                            )
                        }
                    }
                    .onMove { environment.queue.dropManual(from: $0, before: $1) }
                }
                SectionHeading(NowPlayingStrings.afterThat)
                    .frame(height: SectionHeading.rowHeight, alignment: .top)
                    .padding(.top, 20)
                if environment.player.repeatMode == .one {
                    CardNote(NowPlayingStrings.repeatsSong)
                } else if upcoming.isEmpty {
                    CardNote(NowPlayingStrings.nothingAfterQueue)
                } else {
                    ForEach(Array(upcoming.enumerated()), id: \.element.id) { index, song in
                        slice(index, of: upcoming.count) {
                            UpNextRow(
                                song: song,
                                isQueued: false,
                                onPlay: { environment.queue.play(song) },
                                onRemove: nil
                            )
                        }
                    }
                    .moveDisabled(true)
                }
                Color.clear.frame(height: 20)
            }
            .padding(.horizontal, ScreenMetrics.inset + 10)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 10)
        .scrollContentBackground(.hidden)
        .background { BareListStyle() }
        .accessibilityIdentifier("queue.list")
    }

    /// A row on its part of the card that all of them share.
    private func slice(_ index: Int, of count: Int, @ViewBuilder row: () -> some View) -> some View {
        let isFirst = index == 0
        let isLast = index == count - 1
        return row()
            .padding(.horizontal, Self.edge)
            .padding(.top, isFirst ? Self.edge : 0)
            .padding(.bottom, isLast ? Self.edge : 0)
            .hiFiCardSlice(isFirst: isFirst, isLast: isLast)
    }
}

extension QueueViewModel {
    /// A list counts places before the row is taken out, the queue after.
    func dropManual(from source: IndexSet, before destination: Int) {
        guard let from = source.first else { return }
        moveManual(from: from, to: from < destination ? destination - 1 : destination)
    }
}

#Preview {
    QueueView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
