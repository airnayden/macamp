// DownloadsPreferences — where downloads go, what they are saved as and what fetches them.
//
// Every control writes straight into `AppSettings.downloads`, which stores itself, and the
// queue notices by itself; a change handler here would apply everything twice.
//
// A chosen folder has to pass three checks before it is stored, in this order: it is not one
// of MacAMP's own, it does not overlap the karaoke cache (either way round), and MacAMP can
// write into it. The last one creates the folder, so it only runs once the others are through.
//
// The name of this file keeps the prefix that `scripts/check-downloader-boundary.sh` looks
// for: nothing in here may start a program or a network request of its own.
import AppKit
import DesignSystem
import Models
import Services
import SwiftUI

struct DownloadsSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        DownloadsFolderSetting(settings: settings)
        importing
        SettingRow(.downloadsFormat) {
            SettingMenu(
                label: PreferencesStrings.downloadsFormat,
                selection: $settings.downloads.audioFormat,
                choices: DownloadAudioFormat.allCases.map { .init($0, PreferencesStrings.downloadsFormatName($0)) },
                identifier: "preferences.downloads.formatPicker"
            )
        }
        quality
        SettingRow(.downloadsAtOnce) {
            SettingMenu(
                label: PreferencesStrings.downloadsConcurrency,
                selection: $settings.downloads.maxConcurrent,
                choices: DownloadPreferences.concurrencyChoices.map { .init($0, verbatim: $0.formatted()) },
                identifier: "preferences.downloads.concurrencyPicker"
            )
        }
        DownloadsEngineSetting(settings: settings)
    }

    /// Off, a finished song is on the disk and nowhere in the app, which nobody could explain
    /// to themselves; so then this says both ways to get it in.
    private var importing: some View {
        @Bindable var settings = settings
        let isOn = settings.downloads.autoImportEnabled
        return SettingSwitch(
            setting: .downloadsImport,
            state: isOn ? nil : Text(PreferencesStrings.downloadsAutoImportOffCaption),
            isOn: $settings.downloads.autoImportEnabled,
            identifier: "preferences.downloads.autoImportToggle"
        ) {}
    }

    /// FLAC takes no quality at all, so offering one would promise what cannot happen.
    private var quality: some View {
        @Bindable var settings = settings
        let isLossless = settings.downloads.audioFormat == .flac
        return SettingRow(
            .downloadsQuality,
            state: isLossless ? Text(PreferencesStrings.downloadsQualityLosslessCaption) : nil
        ) {
            SettingMenu(
                label: PreferencesStrings.downloadsQuality,
                selection: $settings.downloads.audioQuality,
                choices: DownloadAudioQuality.allCases.map { .init($0, PreferencesStrings.downloadsQualityName($0)) },
                identifier: "preferences.downloads.qualityPicker"
            )
            .disabled(isLossless)
        }
    }
}

// MARK: - Folder

private struct DownloadsFolderSetting: View {
    let settings: AppSettings
    @State private var rejection: DownloadsDestinationRejection?

    var body: some View {
        SettingRow(.downloadsFolder) {
            HStack(spacing: 8) {
                MetalButton(PreferencesStrings.downloadsResetDestination, action: reset)
                    .help(Text(PreferencesStrings.downloadsResetDestinationHelp))
                    .accessibilityIdentifier("preferences.downloads.resetButton")
                MetalButton(PreferencesStrings.downloadsChooseDestination, action: choose)
                    .help(Text(PreferencesStrings.downloadsChooseDestinationHelp))
                    .accessibilityIdentifier("preferences.downloads.chooseButton")
            }
        } below: {
            SettingPath(path: path, identifier: "preferences.downloads.destinationPath")
            if let rejection {
                SettingNotice(kind: .warning, text: Text(rejection.message))
                    .accessibilityIdentifier("preferences.downloads.destinationRejection")
            }
        }
    }

    /// The folder the queue really writes to, whether it was chosen or not.
    private var path: String {
        DownloadDestinationLocation.resolve(configuredPath: settings.downloads.destinationPath).path
    }

    private func choose() {
        guard let url = FolderChooser.chosen() else { return }
        // The karaoke cache may have been moved, so the folder it has right now counts.
        let cache = settings.karaokeCacheDirectoryPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? InstrumentalCacheLocation.defaultDirectory()
        Task {
            // Looks at the disk and may make macOS ask for permission: not on the main thread.
            let refusal = await Task.detached {
                DownloadsDestinationRejection.reject(url, karaokeCacheDirectory: cache)
            }.value
            rejection = refusal
            settings.downloads = settings.downloads.choosingDestination(url, refusal: refusal)
        }
    }

    private func reset() {
        rejection = nil
        settings.downloads.destinationPath = nil
    }
}

/// Why a chosen downloads folder was refused.
enum DownloadsDestinationRejection: Equatable {
    /// MacAMP's own Application Support / Caches containers.
    case appInternal
    /// Equal to, inside, or containing the current karaoke instrumental cache.
    case karaokeCache
    /// MacAMP's own probe write into the folder was refused.
    case notWritable

    var message: LocalizedStringResource {
        switch self {
        case .appInternal: PreferencesStrings.downloadsDestinationAppInternal
        case .karaokeCache: PreferencesStrings.downloadsDestinationKaraokeCache
        case .notWritable: PreferencesStrings.downloadsDestinationNotWritable
        }
    }

    /// The reason `url` cannot be a downloads destination, or `nil` when it can.
    ///
    /// The karaoke check is BIDIRECTIONAL by construction: passing the candidate as the
    /// sole "root" makes `insideRoot` mean "the cache sits under the candidate" and
    /// `containsRoot` mean "the cache contains the candidate", and either is an overlap.
    /// Same call shape `LibraryAccessController.rejectionReason(for:)` uses.
    ///
    /// `nonisolated` and filesystem-only, so the caller can run it off the main actor.
    static func reject(_ url: URL, karaokeCacheDirectory: URL?) -> DownloadsDestinationRejection? {
        if CacheDirectoryOverlapPolicy.isSystemInternalLocation(url) {
            return .appInternal
        }
        if let karaokeCacheDirectory,
           CacheDirectoryOverlapPolicy.overlap(cacheDirectory: karaokeCacheDirectory, roots: [url]) != nil
        {
            return .karaokeCache
        }
        return DownloadDestinationProbe.isWritable(url) ? nil : .notWritable
    }
}

extension DownloadPreferences {
    /// The preferences after choosing `url` as the destination: unchanged when the
    /// choice was refused.
    ///
    /// A function rather than an early `return` in the pane so "a refused folder never
    /// reaches `UserDefaults`" is an invariant a test can drive, instead of a guard
    /// whose absence would only show up as a bad folder already persisted.
    func choosingDestination(_ url: URL, refusal: DownloadsDestinationRejection?) -> DownloadPreferences {
        guard refusal == nil else { return self }
        var updated = self
        updated.destinationPath = url.path
        return updated
    }
}
