// DownloadLinkBar — the one way a YouTube link enters MacAMP: a field that grows with the
// links pasted into it, the format to save in, and what became of the last paste.
//
// Nothing is dropped silently. A link that is already queued, and a line that is no link,
// are both named, because the same video downloaded twice into one folder fails with an
// error nobody can read. A playlist is only counted at first and waits to be confirmed.
//
// This file constructs no `Process` and no `URLSession` — `macOS/Sources/Downloads` is
// scanned wholesale by `scripts/check-downloader-boundary.sh`.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct DownloadLinkBar: View {
    let model: DownloadsViewModel

    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @FocusState private var isFocused: Bool
    @State private var text = ""
    @State private var result: DownloadPasteResult?
    @State private var playlist: EnqueueOutcome.PendingPlaylist?
    @State private var confirmation: String?
    /// How many of the pasted links were downloaded before. Only for information: they are
    /// downloaded again regardless.
    @State private var known = 0
    @State private var isBusy = false

    private static let namedLines = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                field
                DownloadFormatMenu()
                    .padding(.vertical, 5)
                Button(action: submit) { Text(MacAMPStrings.downloadsPasteAdd) }
                    .buttonStyle(HiFiControlStyle(tone: .primary))
                    .disabled(isBusy || !hasText)
                    .help(Text(MacAMPStrings.downloadsPasteAddHelp))
                    .pointingHandCursor()
                    .accessibilityIdentifier("downloads.link.add")
                    .padding(.vertical, 5)
            }
            if isBusy {
                working
            } else if hasReport {
                report
            }
        }
        .padding(14)
        .metalCase()
        .onAppear(perform: takeFocusIfAsked)
        .onChange(of: nav.asksForDownloadLink) { _, _ in takeFocusIfAsked() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("downloads.link")
    }

    private var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var field: some View {
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tokens.hifi.gold.dark.color)
                .accessibilityHidden(true)
            TextField(
                text: $text,
                prompt: Text(MacAMPStrings.downloadsPasteTitle).foregroundStyle(tokens.hifi.textSoft.dark.color),
                axis: .vertical
            ) {
                Text(MacAMPStrings.downloadsPasteEditorLabel)
            }
            .textFieldStyle(.plain)
            .lineLimit(1 ... 6)
            .font(HiFiFont.display(15))
            .foregroundStyle(tokens.hifi.text.dark.color)
            .focused($isFocused)
            .onSubmit(submit)
            .disabled(isBusy)
            .help(Text(MacAMPStrings.downloadsPasteMessage))
            .accessibilityIdentifier("downloads.link.field")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onGlass(cornerRadius: 8)
    }

    /// The File menu leads here, also while another screen is open.
    private func takeFocusIfAsked() {
        guard nav.asksForDownloadLink else { return }
        nav.asksForDownloadLink = false
        // At once would do nothing when the page has only just opened.
        DispatchQueue.main.async { isFocused = true }
    }

    // MARK: What became of it

    private var hasReport: Bool {
        summary != nil || playlist != nil
    }

    private var summary: String? {
        confirmation ?? result.flatMap(DownloadsPasteSummary.text(for:))
    }

    /// Reading a link starts `yt-dlp`, which takes seconds before it says anything.
    private var working: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            line(Text(MacAMPStrings.downloadsPasteWorking))
        }
        .padding(.top, 12)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("downloads.link.busy")
    }

    private var report: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                if let summary {
                    Text(verbatim: summary)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .accessibilityIdentifier("downloads.link.report")
                }
                if known > 0 {
                    line(Text(verbatim: MacAMPStrings.downloadsPastePreviouslyDownloadedReport(known)))
                        .accessibilityIdentifier("downloads.link.known")
                }
                if let lines = result?.skippedLines, !lines.isEmpty { skipped(lines) }
                if let playlist { question(playlist) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            CardButton(icon: "xmark", label: MacAMPStrings.downloadsPasteDone, identifier: "downloads.link.dismiss") {
                clearReport()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 12)
        .padding(.leading, 4)
    }

    @ViewBuilder
    private func skipped(_ lines: [String]) -> some View {
        line(Text(MacAMPStrings.downloadsPasteSkippedHeader))
            .accessibilityIdentifier("downloads.link.skipped")
        ForEach(Array(lines.prefix(Self.namedLines).enumerated()), id: \.offset) { _, text in
            line(Text(verbatim: text))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.leading, 12)
        }
        if lines.count > Self.namedLines {
            line(Text(verbatim: MacAMPStrings.downloadsPasteSkippedMore(lines.count - Self.namedLines)))
                .padding(.leading, 12)
        }
    }

    private func line(_ text: Text) -> some View {
        text
            .font(.system(size: 13))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
    }

    private func question(_ playlist: EnqueueOutcome.PendingPlaylist) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(MacAMPStrings.downloadsPlaylistTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .accessibilityIdentifier("downloads.link.playlist")
                line(Text(verbatim: playlist.capped
                        ? MacAMPStrings.downloadsPlaylistCapped(playlist.count)
                        : MacAMPStrings.downloadsPlaylistCount(playlist.count)))
            }
            HStack(spacing: 10) {
                Button { confirm(playlist) } label: {
                    Text(verbatim: playlist.capped
                        ? MacAMPStrings.downloadsPlaylistAddCapped(playlist.count)
                        : MacAMPStrings.downloadsPlaylistAdd(playlist.count))
                }
                .buttonStyle(HiFiControlStyle(tone: .primary))
                .accessibilityIdentifier("downloads.link.playlistAdd")
                Button { self.playlist = nil } label: { Text(MacAMPStrings.downloadsPlaylistSkip) }
                    .buttonStyle(HiFiControlStyle())
                    .help(Text(MacAMPStrings.downloadsPlaylistSkipHelp))
                    .accessibilityIdentifier("downloads.link.playlistSkip")
            }
            .pointingHandCursor()
        }
        .padding(.top, summary == nil ? 0 : 6)
    }

    // MARK: Actions

    /// Empties the field once its links are queued, so that they are not queued again.
    private func submit() {
        guard !isBusy, hasText else { return }
        let pasted = text
        clearReport()
        isBusy = true
        Task {
            let outcome = await model.submit(pastedText: pasted)
            result = outcome
            playlist = outcome.report.pendingPlaylist
            if !outcome.report.isEmpty { text = "" }
            isBusy = false
            // Last, so that no part of the paste ever waits for it.
            let links = DownloadPasteInput.parse(pasted).urls
            if !links.isEmpty { known = await model.previouslyDownloadedCount(in: links) }
        }
    }

    /// A playlist the queue has let go of in the meantime adds nothing, and the report says so.
    private func confirm(_ held: EnqueueOutcome.PendingPlaylist) {
        clearReport()
        isBusy = true
        Task {
            let report = await model.confirmPlaylist(held.token)
            confirmation = report.added > 0
                ? MacAMPStrings.downloadsPasteAddedReport(report.added)
                : String(localized: MacAMPStrings.downloadsPlaylistExpiredReport)
            isBusy = false
        }
    }

    private func clearReport() {
        result = nil
        playlist = nil
        confirmation = nil
        known = 0
    }
}

/// The format and quality new downloads are saved in: the same choice as in the settings.
private struct DownloadFormatMenu: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var settings = settings
        Menu {
            Picker(selection: $settings.downloads.audioFormat) {
                ForEach(DownloadAudioFormat.allCases, id: \.self) { format in
                    Text(PreferencesStrings.downloadsFormatName(format)).tag(format)
                }
            } label: {
                Text(PreferencesStrings.downloadsFormat)
            }
            .pickerStyle(.inline)
            // A lossless file has no quality to choose.
            if settings.downloads.audioFormat != .flac {
                Picker(selection: $settings.downloads.audioQuality) {
                    ForEach(DownloadAudioQuality.allCases, id: \.self) { quality in
                        Text(PreferencesStrings.downloadsQualityName(quality)).tag(quality)
                    }
                } label: {
                    Text(PreferencesStrings.downloadsQuality)
                }
                .pickerStyle(.inline)
            }
        } label: {
            HStack(spacing: 7) {
                Text(verbatim: DownloadHistoryEntryFormat.formatToken(settings.downloads.audioFormat.rawValue))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .help(Text(PreferencesStrings.downloadsFormatHelp))
        .accessibilityLabel(Text(PreferencesStrings.downloadsFormat))
        .accessibilityIdentifier("downloads.format")
    }
}

/// The counts of a paste that are not zero, in one line.
private enum DownloadsPasteSummary {
    /// `nil` for a paste that held only a playlist: the question about it says it all.
    static func text(for result: DownloadPasteResult) -> String? {
        var parts: [String] = []
        if result.linkCount > 0 { parts.append(MacAMPStrings.downloadsPasteLinksReport(result.linkCount)) }
        if result.report.duplicatesDropped > 0 {
            parts.append(MacAMPStrings.downloadsPasteDuplicatesReport(result.report.duplicatesDropped))
        }
        if !result.skippedLines.isEmpty {
            parts.append(MacAMPStrings.downloadsPasteSkippedReport(result.skippedLines.count))
        }
        if !parts.isEmpty { return parts.joined(separator: ", ") }
        return result.report.needsConfirmation ? nil : String(localized: MacAMPStrings.downloadsPasteNothingReport)
    }
}
