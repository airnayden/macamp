// DownloadHistoryActions — what can be done with a download that is over, whether it
// arrived or not. None of it touches the downloaded file.
import AppKit
import os
import Persistence
import ViewModels

@MainActor
struct DownloadHistoryActions {
    let history: DownloadHistoryViewModel
    let queue: DownloadsViewModel

    private static let log = Logger(subsystem: "si.macamp.MacAMP", category: "downloads.history")

    func load() async {
        await attempt("read") { try await history.loadInitial() }
    }

    /// Reads on once the last row that was read comes into view.
    func loadMore(after entry: DownloadHistoryRecord) {
        guard let index = history.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        // Failures stand in a list of their own, so the last row of one list may not be
        // the last one read.
        let rest = history.entries[(index + 1)...]
        guard rest.allSatisfy({ ($0.failureReason == nil) != (entry.failureReason == nil) }) else { return }
        Task { await attempt("read") { try await history.loadMore() } }
    }

    /// Shows the file in Finder.
    func reveal(_ entry: DownloadHistoryRecord) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.filePath)])
    }

    /// Queues the link again. The queue itself drops one that is already on its way.
    func downloadAgain(_ entry: DownloadHistoryRecord) {
        Task {
            if entry.failureReason == nil {
                guard let url = URL(string: entry.sourceURL) else { return }
                _ = await queue.enqueue(urls: [url])
            } else {
                await attempt("retried") { _ = try await history.retry(entry, using: queue) }
            }
        }
    }

    func forget(_ entry: DownloadHistoryRecord) {
        Task { await attempt("changed") { try await history.remove(id: entry.id) } }
    }

    func forgetAll() {
        Task { await attempt("cleared") { try await history.clearAll() } }
    }

    private func attempt(_ what: String, _ work: () async throws -> Void) async {
        do {
            try await work()
        } catch {
            Self.log.error("history not \(what, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
