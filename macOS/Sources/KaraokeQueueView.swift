// KaraokeQueueView — the karaoke versions that are being made: the one in progress, and the
// ones waiting, which can be dragged into another order.
//
// `KaraokeQueueStore` knows what is in the queue and how far the first one is;
// `KaraokeQueueViewModel` finds the songs. Every change goes through
// `environment.karaokeRender`, and the list follows what it answers.
import DesignSystem
import Persistence
import Separation
import SwiftUI
import ViewModels

struct KaraokeQueueView: View {
    @Environment(AppEnvironment.self) private var environment

    @State private var model: KaraokeQueueViewModel?

    private static let gap: CGFloat = 10

    var body: some View {
        VStack(spacing: 0) {
            header
            if isEmpty {
                EmptyScreen(
                    icon: LibrarySection.karaokeQueue.systemImage,
                    title: MacAMPStrings.karaokeQueueEmptyTitle,
                    message: MacAMPStrings.karaokeQueueEmptyMessage
                )
            } else {
                list
            }
        }
        .task(id: loadKey) { await load() }
    }

    private var store: KaraokeQueueStore {
        environment.karaokeQueueStore
    }

    private var isEmpty: Bool {
        store.currentPath == nil && store.pendingPaths.isEmpty
    }

    /// `version` only changes with what is in the queue, never with the progress.
    private struct LoadKey: Equatable {
        let profileId: Int64
        let version: Int
    }

    private var loadKey: LoadKey {
        LoadKey(
            profileId: TrackRowActions(environment: environment).activeProfileId,
            version: store.version
        )
    }

    // MARK: Header

    /// The button says what it would do: hold a queue that is working, start any other. A
    /// queue that stopped because the disk is full looks like any that waits, and "Resume"
    /// tries again; a toast has said why it stopped.
    private var header: some View {
        let isWorking = store.isWorking
        return ScreenHeader(
            title: String(localized: LibrarySection.karaokeQueue.label),
            detail: store.isPaused && !isEmpty ? String(localized: MacAMPStrings.karaokeQueuePausedNotice) : nil
        ) {
            EmptyView()
        } buttons: {
            HeaderButton(
                icon: isWorking ? "pause.fill" : "play.fill",
                title: isWorking ? MacAMPStrings.karaokeQueuePause : MacAMPStrings.karaokeQueueResume
            ) {
                if isWorking {
                    environment.karaokeRender?.pause()
                } else {
                    environment.karaokeRender?.resume()
                }
            }
            .disabled(isEmpty)
            .accessibilityIdentifier("karaokeQueue.pauseButton")
            RightPanelButton()
        }
    }

    // MARK: List

    private var list: some View {
        List {
            Group {
                if let path = store.currentPath {
                    heading(MacAMPStrings.karaokeQueueNowRenderingHeader)
                    KaraokeNowCard(path: path, song: model?.currentRow?.track) {
                        environment.karaokeRender?.stopCurrent()
                    }
                    .padding(.bottom, Self.gap * 2)
                }
                let waiting = waiting
                if !waiting.isEmpty {
                    heading(MacAMPStrings.karaokeQueuePendingHeader)
                    ForEach(waiting) { item in
                        let file = URL(fileURLWithPath: item.path)
                        KaraokeWaitingCard(
                            item: item,
                            canMove: waiting.count > 1,
                            onStart: { environment.karaokeRender?.startNow(file) },
                            onRemove: { environment.karaokeRender?.removePending(file) }
                        )
                        .padding(.bottom, Self.gap)
                    }
                    .onMove { move(waiting, from: $0, to: $1) }
                }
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
        .accessibilityIdentifier("karaokeQueue.list")
    }

    private func heading(_ words: LocalizedStringResource) -> some View {
        SectionHeading(words)
            .frame(height: SectionHeading.rowHeight, alignment: .top)
    }

    /// One card for each file, in the queue's order. A file with a cue sheet beside it holds
    /// several songs, and they get their karaoke version together.
    private var waiting: [WaitingFile] {
        let songs = Dictionary(grouping: model?.pendingRows.map(\.track) ?? [], by: \.filePath)
        return store.pendingPaths.map { WaitingFile(path: $0, song: songs[$0]?.first) }
    }

    /// SwiftUI names the row to insert before, the queue wants the row's place afterwards.
    private func move(_ waiting: [WaitingFile], from source: IndexSet, to destination: Int) {
        guard let from = source.first, from < waiting.count else { return }
        environment.karaokeRender?.movePending(
            URL(fileURLWithPath: waiting[from].path),
            to: destination > from ? destination - 1 : destination
        )
    }

    private func load() async {
        let profileId = loadKey.profileId
        let model = model ?? KaraokeQueueViewModel(
            repository: TrackRepository(environment.database),
            activeProfileId: profileId
        )
        self.model = model
        model.activeProfileId = profileId
        try? await model.resolve(currentPath: store.currentPath, pendingPaths: store.pendingPaths)
    }
}

// MARK: - Previews

#if DEBUG
    private struct KaraokeQueueFixture {
        let path: String
        let songTitle: String
        let artist: String
    }

    private extension AppEnvironment {
        /// Seeds the preview database with the queue's tracks and populates the
        /// karaoke queue store so the queue view renders a current + pending state.
        static func karaokeQueuePreview(
            current: KaraokeQueueFixture?,
            pending: [KaraokeQueueFixture],
            paused: Bool,
            progress: Double
        ) -> AppEnvironment {
            let environment = AppEnvironment.preview()
            let fixtures = (current.map { [$0] } ?? []) + pending
            try? environment.database.writer.write { database in
                for fixture in fixtures {
                    var record = TrackRecord(
                        filePath: fixture.path,
                        title: fixture.songTitle,
                        sortTitle: fixture.songTitle.lowercased(),
                        artistName: fixture.artist,
                        duration: 210,
                        availability: .present
                    )
                    try record.insert(database)
                }
            }
            environment.karaokeQueueStore.ingest(snapshot: KaraokeQueueSnapshot(
                currentURL: current.map { URL(fileURLWithPath: $0.path) },
                pendingURLs: pending.map { URL(fileURLWithPath: $0.path) },
                isPaused: paused
            ))
            if let current {
                environment.karaokeQueueStore.ingestProgress(
                    url: URL(fileURLWithPath: current.path),
                    fraction: progress
                )
            }
            return environment
        }
    }

    #Preview("Empty") {
        KaraokeQueueView()
            .environment(AppEnvironment.preview())
            .environment(AppSettings.preview)
            .environment(NavigationModel())
            .designTokens(.standard)
            .frame(width: 720, height: 480)
    }

    #Preview("Current + pending") {
        KaraokeQueueView()
            .environment(AppEnvironment.karaokeQueuePreview(
                current: KaraokeQueueFixture(path: "/music/aurora.flac", songTitle: "Aurora Anthem", artist: "Nova"),
                pending: [
                    KaraokeQueueFixture(path: "/music/zephyr.flac", songTitle: "Zephyr Waltz", artist: "Nova"),
                    KaraokeQueueFixture(path: "/music/ember.flac", songTitle: "Ember Drift", artist: "Halcyon"),
                ],
                paused: false,
                progress: 0.45
            ))
            .environment(AppSettings.preview)
            .environment(NavigationModel())
            .designTokens(.standard)
            .frame(width: 720, height: 480)
    }

    #Preview("Paused") {
        KaraokeQueueView()
            .environment(AppEnvironment.karaokeQueuePreview(
                current: KaraokeQueueFixture(path: "/music/aurora.flac", songTitle: "Aurora Anthem", artist: "Nova"),
                pending: [
                    KaraokeQueueFixture(path: "/music/zephyr.flac", songTitle: "Zephyr Waltz", artist: "Nova"),
                ],
                paused: true,
                progress: 0.2
            ))
            .environment(AppSettings.preview)
            .environment(NavigationModel())
            .designTokens(.standard)
            .frame(width: 720, height: 480)
    }
#endif
