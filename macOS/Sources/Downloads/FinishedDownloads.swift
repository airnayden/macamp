// FinishedDownloads — what has arrived, the newest first. A file that is in the library
// can be played right here.
//
// The list keeps what it knew at the time. A file moved or deleted since keeps its row,
// only its folder button goes dim. Whether it is there is looked up each time the row is
// drawn, since nothing tells the app when that changes.
import DesignSystem
import Foundation
import Observation
import Persistence
import Services
import SwiftUI
import ViewModels

/// The songs of the library that finished downloads have become.
@MainActor
@Observable
final class ArrivedSongs {
    private var songs: [String: TrackRecord] = [:]

    subscript(entry: DownloadHistoryRecord) -> TrackRecord? {
        songs[entry.filePath]
    }

    func find(_ history: DownloadHistoryViewModel, in environment: AppEnvironment) async {
        let paths = history.finished.map(\.filePath)
        let found = try? await TrackRepository(environment.database).tracks(atPaths: paths)
        guard !Task.isCancelled else { return }
        songs = found ?? [:]
    }
}

/// The parts of the list. The screen puts them on a card of their own, or into the list of
/// what is on its way.
@MainActor
struct FinishedDownloads {
    let history: DownloadHistoryViewModel
    let arrived: ArrivedSongs
    let sheets: SongSheets
    let actions: DownloadHistoryActions

    private static let edge: CGFloat = 10

    var heading: some View {
        FinishedHeading(canClear: !history.entries.isEmpty, onClear: actions.forgetAll)
    }

    @ViewBuilder
    var card: some View {
        let count = history.finished.count
        if count == 0 {
            CardNote(MacAMPStrings.downloadsHistoryEmptyTitle)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) { rows(inSlices: false) }
                    .padding(Self.edge)
            }
            .fadesAtEnds(6)
            .frame(maxHeight: CGFloat(count) * FinishedDownloadRow.height + Self.edge * 2)
            .hiFiCard()
            .accessibilityIdentifier("downloads.history.list")
        }
    }

    func rows(inSlices: Bool) -> some View {
        let entries = history.finished
        return ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
            let isFirst = index == 0
            let isLast = index == entries.count - 1
            let row = FinishedDownloadRow(
                entry: entry,
                song: arrived[entry],
                position: index,
                sheets: sheets,
                actions: actions,
                songs: { entries.compactMap { arrived[$0] } }
            )
            Group {
                if inSlices {
                    row
                        .padding(.horizontal, Self.edge)
                        .padding(.top, isFirst ? Self.edge : 0)
                        .padding(.bottom, isLast ? Self.edge : 0)
                        .hiFiCardSlice(isFirst: isFirst, isLast: isLast)
                        .padding(.bottom, isLast ? 20 : 0)
                } else {
                    row
                }
            }
            .onAppear { actions.loadMore(after: entry) }
        }
        .moveDisabled(true)
    }
}

private struct FinishedHeading: View {
    let canClear: Bool
    let onClear: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var asksToClear = false

    var body: some View {
        HStack(alignment: .top) {
            SectionHeading(MacAMPStrings.downloadsFinishedHeader)
            Spacer()
            if canClear {
                Button { asksToClear = true } label: {
                    Text(MacAMPStrings.downloadsHistoryClear)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                        .contentShape(Rectangle())
                        .wordShade(height: 30, fade: .around)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(Text(MacAMPStrings.downloadsHistoryClearHelp))
                .accessibilityIdentifier("downloads.history.clearButton")
            }
        }
        .frame(height: SectionHeading.rowHeight, alignment: .top)
        .confirmationDialog(Text(MacAMPStrings.downloadsHistoryClearConfirmTitle), isPresented: $asksToClear) {
            Button(role: .destructive, action: onClear) {
                Text(MacAMPStrings.downloadsHistoryClearConfirmAction)
            }
            .accessibilityIdentifier("downloads.history.clearConfirm")
            Button(role: .cancel) {} label: { Text(MacAMPStrings.downloadsHistoryClearCancel) }
                .accessibilityIdentifier("downloads.history.clearCancel")
        } message: {
            Text(MacAMPStrings.downloadsHistoryClearConfirmMessage)
        }
    }
}

private struct FinishedDownloadRow: View {
    let entry: DownloadHistoryRecord
    /// The song the file became, while the library has it.
    let song: TrackRecord?
    let position: Int
    let sheets: SongSheets
    let actions: DownloadHistoryActions
    /// All of the list that can be played.
    let songs: () -> [TrackRecord]

    static let height: CGFloat = 52

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        let isThere = FileManager.default.fileExists(atPath: entry.filePath)
        HStack(spacing: 12) {
            cover
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: DownloadHistoryEntryFormat.displayTitle(title: entry.title, sourceURL: entry.sourceURL))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isCurrent
                        ? CoverGlow.macAMP.glyph(for: scheme).color
                        : tokens.hifi.text.resolve(scheme))
                    .accessibilityIdentifier("downloads.history.row.\(position)")
                Text(verbatim: about)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(Text(verbatim: details))
            CardButton(
                icon: "folder",
                label: MacAMPStrings.downloadsHistoryReveal,
                help: isThere ? nil : MacAMPStrings.downloadsHistoryRevealMissing,
                identifier: "downloads.history.row.\(position).revealButton"
            ) { actions.reveal(entry) }
                .disabled(!isThere)
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .frame(height: Self.height)
        .background {
            if isCurrent || isHovered {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tokens.hifi.veil.resolve(scheme).opacity(isCurrent ? 0.13 : 0.07))
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { if song != nil { play() } }
        .contextMenu {
            if let song {
                SongMenu(songs: [song], sheets: sheets, onPlay: play) {
                    Divider()
                    fileItems(isThere: isThere)
                }
            } else {
                fileItems(isThere: isThere)
            }
        }
    }

    @ViewBuilder
    private var cover: some View {
        if let song {
            SongCover(
                track: song,
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isRowHovered: isHovered,
                onPlay: { isCurrent ? environment.player.togglePlayPause() : play() }
            )
        } else {
            DownloadsRowThumbnail(url: nil)
        }
    }

    @ViewBuilder
    private func fileItems(isThere: Bool) -> some View {
        Button { actions.reveal(entry) } label: {
            Label { Text(MacAMPStrings.downloadsHistoryReveal) } icon: { Image(systemName: "folder") }
        }
        .disabled(!isThere)
        Button { actions.downloadAgain(entry) } label: {
            Label { Text(MacAMPStrings.downloadsHistoryRedownload) } icon: { Image(systemName: "arrow.down.circle") }
        }
        Divider()
        Button(role: .destructive) { actions.forget(entry) } label: {
            Label { Text(MacAMPStrings.downloadsHistoryDelete) } icon: { Image(systemName: "trash") }
        }
        // The name alone could be taken to mean the audio file.
        .accessibilityHint(Text(MacAMPStrings.downloadsHistoryDeleteHelp))
    }

    private var isCurrent: Bool {
        song?.id != nil && song?.id == environment.player.currentTrack?.trackID
    }

    /// The list from this song on. The same file can have been downloaded twice.
    private func play() {
        var seen = Set<Int64>()
        TrackRowActions(environment: environment).play(
            songs().filter { seen.insert($0.id ?? 0).inserted }.map { TrackRef(record: $0) },
            startingAt: song?.id,
            source: .librarySection(LibrarySection.downloads.rawValue)
        )
    }

    /// Who made it and when it arrived.
    private var about: String {
        let age = DownloadHistoryEntryFormat.relativeTimestamp(downloadedAt: entry.downloadedAt)
        guard let uploader = entry.uploader, !uploader.isEmpty else { return age }
        return "\(uploader), \(age)"
    }

    /// The exact moment, where the listener was at the time, and what the file is.
    private var details: String {
        let moment = String(localized: MacAMPStrings.downloadsHistoryDownloadedAt(
            DownloadHistoryEntryFormat.absoluteTimestamp(
                downloadedAt: entry.downloadedAt,
                utcOffsetSeconds: entry.utcOffsetSeconds
            )
        ))
        let quality = DownloadHistoryEntryFormat.quality(entry.audioQuality)
            .map { String(localized: PreferencesStrings.downloadsQualityName($0)) }
        let format = DownloadHistoryEntryFormat.formatToken(entry.audioFormat)
        return [moment, [format, quality].compactMap(\.self).joined(separator: ", ")].joined(separator: "\n")
    }
}
