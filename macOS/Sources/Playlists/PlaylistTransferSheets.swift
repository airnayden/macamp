// PlaylistTransferSheets — the export-options sheet for the macOS playlists pane.
// (The post-import "unresolved entries" summary is `PlaylistUnresolvedSheet`.)
import DesignSystem
import os
import Persistence
import SwiftUI
import ViewModels

extension PlaylistFormat {
    /// Non-translatable format token shown in the export picker.
    var displayName: String {
        switch self {
        case .m3u: "M3U"
        case .m3u8: "M3U8"
        case .pls: "PLS"
        case .json: "JSPF (JSON)"
        }
    }
}

/// Picks a file format + path style, then a save destination. The render + write
/// happen off the main actor inside ``PlaylistImportExportViewModel``.
struct PlaylistExportSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    let playlistId: Int64
    let playlistName: String

    @State private var format: PlaylistFormat = .json
    @State private var relativePaths = false
    @State private var isExporting = false
    @State private var exportFailed = false

    var body: some View {
        MetalSheet(title: Text(MacAMPStrings.playlistExportTitle), message: Text(verbatim: playlistName), width: 420) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    label(MacAMPStrings.playlistExportFormat)
                    SettingMenu(
                        label: MacAMPStrings.playlistExportFormat,
                        selection: $format,
                        choices: PlaylistFormat.allCases.map { .init($0, verbatim: $0.displayName) },
                        identifier: "playlist.export.format"
                    )
                }
                HStack {
                    label(MacAMPStrings.playlistExportRelativePaths)
                    Toggle(isOn: $relativePaths) { Text(MacAMPStrings.playlistExportRelativePaths) }
                        .labelsHidden()
                        .toggleStyle(HiFiSwitchStyle())
                        .accessibilityIdentifier("playlist.export.relativePaths")
                }
            }
        } keys: {
            if isExporting { ProgressView().controlSize(.small) }
            MetalButton(MacAMPStrings.playlistCancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            MetalButton(MacAMPStrings.playlistExportAction, isMain: true, action: export)
                .keyboardShortcut(.defaultAction)
                .disabled(isExporting)
        }
        .alert(Text(MacAMPStrings.playlistExportFailedTitle), isPresented: $exportFailed) {
            Button(role: .cancel) {} label: { Text(MacAMPStrings.playlistImportDone) }
        } message: {
            Text(MacAMPStrings.playlistExportFailedMessage)
        }
    }

    private func label(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
    }

    private func export() {
        guard let url = PlaylistFilePanels.chooseExportDestination(
            suggestedName: playlistName,
            format: format
        ) else { return }
        isExporting = true
        Task { await write(to: url) }
    }

    /// Dismisses on success ONLY. `.alert` is attached to this sheet, so dismissing
    /// first — what the previous unconditional `dismiss()` did, paired with a
    /// swallowing `try?` — tore the alert down before it could ever render and made
    /// every failure look exactly like a success.
    private func write(to url: URL) async {
        defer { isExporting = false }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            try await environment.playlistImportExport.exportPlaylist(
                playlistId: playlistId,
                to: url,
                format: format,
                relativePaths: relativePaths
            )
        } catch {
            // A denied scope request (`didAccess == false`) is not itself fatal — a
            // save-panel URL is already writable in an unsandboxed build, and under
            // App Store sandboxing powerbox grants the extension before we ask — so
            // it is reported only when the write it would have authorised failed.
            Self.log.error(
                "playlist export failed (securityScope=\(didAccess, privacy: .public)): \(error, privacy: .public)"
            )
            exportFailed = true
            return
        }
        environment.toast.show(
            text: String(localized: MacAMPStrings.playlistExportSucceeded),
            icon: "square.and.arrow.up"
        )
        dismiss()
    }

    private static let log = Logger(subsystem: "si.macamp.MacAMP", category: "playlist-export")
}
