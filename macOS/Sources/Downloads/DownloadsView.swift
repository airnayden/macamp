// DownloadsView — a field for links on top, what is being downloaded below it, and what
// has arrived.
//
// The history lives here, not on `AppEnvironment`: nothing outside this screen reads it.
// The queue is the other way round, since downloads go on while other screens are open.
//
// This file constructs no `Process` and no `URLSession` — `macOS/Sources/Downloads` is
// scanned wholesale by `scripts/check-downloader-boundary.sh`.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct DownloadsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var history: DownloadHistoryViewModel?

    var body: some View {
        Group {
            if let queue = environment.downloadsModel {
                if let history {
                    DownloadsPage(queue: queue, history: history)
                        .environment(\.downloadThumbnails, environment.downloadThumbnails)
                } else {
                    LoadingScreen()
                }
            } else {
                // Only in the moment before the queue was built at launch.
                EmptyScreen(
                    icon: LibrarySection.downloads.systemImage,
                    title: MacAMPStrings.downloadsQueueUnavailableTitle,
                    message: MacAMPStrings.downloadsQueueUnavailableMessage
                )
            }
        }
        .task {
            guard history == nil else { return }
            history = DownloadHistoryViewModel(repository: DownloadHistoryRepository(environment.database))
        }
    }
}

private struct DownloadsPage: View {
    let queue: DownloadsViewModel
    let history: DownloadHistoryViewModel

    @Environment(AppEnvironment.self) private var environment
    @State private var arrived = ArrivedSongs()
    @State private var sheets = SongSheets()

    private static let besideFrom: CGFloat = 820
    private static let finishedWidth: CGFloat = 370
    private static let edge = ScreenMetrics.inset + 10

    var body: some View {
        VStack(spacing: 0) {
            header
            DownloadLinkBar(model: queue)
                .padding(.horizontal, Self.edge)
                .padding(.bottom, 18)
            if !queue.isEmpty || !history.entries.isEmpty {
                GeometryReader { proxy in lists(isWide: proxy.size.width >= Self.besideFrom) }
            } else if history.hasLoaded {
                EmptyScreen(
                    icon: LibrarySection.downloads.systemImage,
                    title: MacAMPStrings.downloadsQueueEmptyTitle,
                    message: MacAMPStrings.downloadsQueueEmptyMessage
                )
            } else {
                LoadingScreen()
            }
        }
        .songSheets(sheets) { await arrived.find(history, in: environment) }
        .task(id: environment.downloadHistoryRevision) { await actions.load() }
        .task(id: FindKey(ids: history.entries.map(\.id), content: environment.libraryFolders.contentMark)) {
            await arrived.find(history, in: environment)
        }
    }

    private struct FindKey: Equatable {
        let ids: [String]
        let content: LibraryFolderCoordinator.ContentMark
    }

    private var actions: DownloadHistoryActions {
        DownloadHistoryActions(history: history, queue: queue)
    }

    private var header: some View {
        let label = queue.isPaused ? MacAMPStrings.downloadsQueueResume : MacAMPStrings.downloadsQueuePause
        return ScreenHeader(
            title: String(localized: LibrarySection.downloads.label),
            detail: queue.isPaused ? String(localized: MacAMPStrings.downloadsQueuePausedNotice) : nil
        ) {
            EmptyView()
        } buttons: {
            HeaderButton(icon: queue.isPaused ? "play.fill" : "pause.fill", title: label) { queue.togglePaused() }
                .disabled(queue.isEmpty && !queue.isPaused)
                .accessibilityIdentifier("downloads.queue.pauseButton")
            RightPanelButton()
        }
    }

    /// Side by side, or one below the other in a single list.
    @ViewBuilder
    private func lists(isWide: Bool) -> some View {
        let finished = FinishedDownloads(history: history, arrived: arrived, sheets: sheets, actions: actions)
        if isWide {
            HStack(alignment: .top, spacing: 0) {
                DownloadsNow(queue: queue, history: history, actions: actions) { EmptyView() }
                    .padding(.trailing, -10)
                VStack(alignment: .leading, spacing: 0) {
                    finished.heading
                    finished.card
                }
                .frame(width: Self.finishedWidth)
                .padding(.trailing, Self.edge)
                .padding(.bottom, 20)
            }
        } else {
            DownloadsNow(queue: queue, history: history, actions: actions) {
                if !history.finished.isEmpty {
                    finished.heading.padding(.top, 10)
                    finished.rows(inSlices: true)
                }
            }
        }
    }
}

extension DownloadHistoryViewModel {
    var failures: [DownloadHistoryRecord] {
        entries.filter { $0.failureReason != nil }
    }

    var finished: [DownloadHistoryRecord] {
        entries.filter { $0.failureReason == nil }
    }
}

#Preview {
    DownloadsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(width: 900, height: 600)
}
