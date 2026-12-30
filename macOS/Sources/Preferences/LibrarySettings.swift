// LibrarySettings — the music folders, and what is looked up about the songs in them.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct LibrarySettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        FoldersSetting()
        EnrichSetting()
        SettingSwitch(.onlineInfo, isOn: $settings.onlineDataEnabled, identifier: "preferences.online.info")
        SettingSwitch(.onlineLyrics, isOn: $settings.onlineLyricsEnabled, identifier: "preferences.online.lyrics")
        SettingSwitch(.onlineCovers, isOn: $settings.onlineCoversEnabled, identifier: "preferences.online.covers")
    }
}

// MARK: - Folders

private struct FoldersSetting: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let access = environment.libraryAccess
        SettingRow(.folders) {
            MetalButton(FileAccessStrings.addFolder, icon: "plus") {
                Task { await access.requestAccess() }
            }
        } below: {
            if access.hasDeniedAccess { denied(access) }
            if access.roots.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    SettingWords(title: FileAccessStrings.emptyTitle, detail: Text(FileAccessStrings.emptyMessage))
                }
            } else {
                VStack(spacing: 6) {
                    ForEach(access.roots) { root in
                        LibraryRootRow(root: root) { access.removeRoot(root) }
                    }
                }
                MetalButton(FileAccessStrings.refresh, icon: "arrow.clockwise") {
                    environment.libraryFolders.refreshLibrary()
                }
            }
        }
    }

    private func denied(_ access: LibraryAccessController) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingNotice(kind: .warning, text: Text(FileAccessStrings.deniedTitle))
            SettingDetail(FileAccessStrings.deniedMessage)
            MetalButton(FileAccessStrings.openSettings, action: access.openSystemSettings)
        }
    }
}

/// One music folder: its name, where it is, whether it can be read, and a button to
/// take it out.
struct LibraryRootRow: View {
    let root: LibraryRoot
    let onRemove: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "folder")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: root.url.lastPathComponent)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Text(verbatim: root.url.path)
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .truncationMode(.middle)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if root.status != .accessible {
                SettingNotice(kind: .warning, text: Text(statusName))
            }
            GlyphButton("trash", FileAccessStrings.removeFolder, action: onRemove)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 7)
        .hiFiCard(cornerRadius: 8)
    }

    private var statusName: LocalizedStringResource {
        switch root.status {
        case .accessible: FileAccessStrings.statusAccessible
        case .denied: FileAccessStrings.statusDenied
        case .missing: FileAccessStrings.statusMissing
        }
    }
}

// MARK: - Missing details

/// Looks up what is missing about new songs, and shows how far that has got. While nothing
/// is being looked up it says what the last pass did, or how complete the library is.
struct EnrichSetting: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var settings = settings
        let model = environment.enrichmentViewModel
        // Read here, so that the counter follows the view model that says when it moved.
        let progress = environment.enrichment.progress
        SettingSwitch(setting: .enrich, isOn: $settings.autoEnrichOnImport, identifier: "preferences.enrich.toggle") {
            Group {
                if model.isRunning {
                    SettingProgress(
                        title: EnrichmentStrings.enrichingTitle,
                        counter: Text(EnrichmentStrings.count(completed: progress.completed, total: progress.total)),
                        fraction: model.progressFraction,
                        song: model.currentTrack,
                        isPaused: model.isPaused,
                        prefix: "preferences.enrich",
                        onPause: { model.pause() },
                        onResume: { model.resume() },
                        onStop: { model.stop() }
                    )
                } else {
                    BesideOrBelow {
                        SettingDetail(Self.resource(for: model.idleSummary(completed: progress.completed)))
                        MetalButton(EnrichmentStrings.enrichNow) { model.start() }
                            .accessibilityIdentifier("preferences.enrich.now")
                    }
                }
            }
            .task { await model.refreshCoverage() }
        }
    }

    /// Mentions songs without lyrics only once somebody has looked for lyrics.
    static func resource(for summary: EnrichmentViewModel.IdleSummary) -> LocalizedStringResource {
        switch summary {
        case let .enriched(count):
            EnrichmentStrings.enrichedSummary(count: count)
        case let .coverage(counts) where counts.tracksProbedNoLyrics > 0:
            EnrichmentStrings.coverageSummaryProbed(
                withLyrics: counts.tracksWithLyrics,
                presentTracks: counts.presentTracks,
                noLyricsFound: counts.tracksProbedNoLyrics,
                missingDetails: counts.tracksMissingCoreMetadata
            )
        case let .coverage(counts):
            EnrichmentStrings.coverageSummary(
                withLyrics: counts.tracksWithLyrics,
                presentTracks: counts.presentTracks,
                missingDetails: counts.tracksMissingCoreMetadata
            )
        case .upToDate:
            EnrichmentStrings.upToDate
        }
    }
}
