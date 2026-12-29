// DownloadsNow — what is on its way: running downloads, the ones waiting for their turn,
// which can be dragged into another order, and the ones that failed.
//
// Pausing keeps new downloads from starting. Running ones go on, so they stay here and
// keep saying what they really do.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct DownloadsNow<Below: View>: View {
    let queue: DownloadsViewModel
    let history: DownloadHistoryViewModel
    let actions: DownloadHistoryActions
    /// What follows in the same list, where there is no room beside it.
    @ViewBuilder let below: Below

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private let gap: CGFloat = 10

    var body: some View {
        List {
            Group {
                SectionHeading(MacAMPStrings.downloadsQueueDownloadingHeader)
                    .frame(height: SectionHeading.rowHeight, alignment: .top)
                if queue.isEmpty {
                    CardNote(MacAMPStrings.downloadsQueueIdle)
                        .padding(.bottom, gap)
                } else {
                    ForEach(Array(queue.activeRows.enumerated()), id: \.element.id) { index, leaf in
                        DownloadsActiveRow(leaf: leaf, position: index, isPaused: queue.isPaused) {
                            queue.cancel(leaf.id)
                        }
                        .padding(.bottom, gap)
                    }
                    .moveDisabled(true)
                    waiting
                }
                failures
                below
            }
            .padding(.leading, ScreenMetrics.inset + 10)
            .padding(.trailing, ScreenMetrics.inset + 10)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 10)
        .scrollContentBackground(.hidden)
        .background { BareListStyle() }
        .accessibilityIdentifier("downloads.now")
    }

    // MARK: Waiting

    @ViewBuilder
    private var waiting: some View {
        let rows = queue.pendingRows
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            DownloadsWaitingRow(row: row, position: index, canMove: rows.count > 1) { queue.remove(row.id) }
                .padding(.bottom, gap)
        }
        .onMove(perform: move)
        if queue.pendingOverflow > 0 {
            Text(verbatim: MacAMPStrings.downloadsQueueOverflow(queue.pendingOverflow))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .wordShade(height: 26, fade: .around)
                .frame(height: SectionHeading.rowHeight)
                .accessibilityIdentifier("downloads.queue.overflow")
        }
    }

    /// SwiftUI names the row to insert before, the queue wants the row's place afterwards.
    private func move(from source: IndexSet, to destination: Int) {
        let rows = queue.pendingRows
        guard let from = source.first, from < rows.count else { return }
        queue.move(rows[from].id, to: destination > from ? destination - 1 : destination)
    }

    // MARK: Failed

    @ViewBuilder
    private var failures: some View {
        if !history.failures.isEmpty {
            SectionHeading(MacAMPStrings.downloadsFailedHeader)
                .frame(height: SectionHeading.rowHeight, alignment: .top)
                .padding(.top, gap)
            ForEach(Array(history.failures.enumerated()), id: \.element.id) { index, entry in
                DownloadsFailedRow(
                    entry: entry,
                    position: index,
                    onRetry: { actions.downloadAgain(entry) },
                    onForget: { actions.forget(entry) }
                )
                .padding(.bottom, gap)
                .onAppear { actions.loadMore(after: entry) }
            }
        }
    }
}
