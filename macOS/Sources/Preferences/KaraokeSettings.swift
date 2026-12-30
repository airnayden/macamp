// KaraokeSettings — songs without the voice: whether they are made, how good they are, and
// the room they take on the disk.
//
// The work behind these is connected by `AppEnvironment` through closures on `AppSettings`.
// Before that, and in previews, the switches only store what was chosen.
import DesignSystem
import Models
import Separation
import SwiftUI

struct KaraokeSettings: View {
    @Environment(AppSettings.self) private var settings
    @State private var canRun = true

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(setting: .karaokeMode, isOn: $settings.karaokeEnabled, identifier: "preferences.karaoke.toggle") {
            if settings.karaokeEnabled, !canRun {
                SettingNotice(kind: .warning, text: Text(PreferencesStrings.karaokeUnavailable))
            }
        }
        .task { canRun = await settings.karaokeSeparatorAvailable?() ?? true }
        .onChange(of: settings.karaokeEnabled) { _, isOn in settings.onKaraokeEnabledChanged?(isOn) }
        SettingRow(.karaokeQuality) {
            SettingMenu(label: PreferencesStrings.karaokeQuality, selection: $settings.karaokeQuality, choices: [
                .init(.standard, PreferencesStrings.karaokeQualityStandard),
                .init(.lossless, PreferencesStrings.karaokeQualityLossless),
            ], identifier: "preferences.karaoke.quality")
        }
        .onChange(of: settings.karaokeQuality) { _, quality in settings.onKaraokeQualityChanged?(quality) }
        KaraokeFolderSetting()
        KaraokeLimitSetting()
        KaraokeSpaceSetting()
    }
}

// MARK: - Folder

private struct KaraokeFolderSetting: View {
    private enum Outcome {
        case freshStart, failed, rejected(String)
    }

    @Environment(AppSettings.self) private var settings
    @State private var outcome: Outcome?

    var body: some View {
        SettingRow(.karaokeFolder) {
            HStack(spacing: 8) {
                MetalButton(PreferencesStrings.karaokeResetDirectory) { change(to: nil) }
                MetalButton(PreferencesStrings.karaokeChooseDirectory) {
                    if let url = FolderChooser.chosen() { change(to: url) }
                }
            }
        } below: {
            SettingPath(path: path, identifier: "preferences.karaoke.folder")
            switch outcome {
            case .freshStart: SettingNotice(kind: .info, text: Text(PreferencesStrings.karaokeCacheFreshStart))
            case .failed: SettingNotice(kind: .warning, text: Text(PreferencesStrings.karaokeCacheChangeFailed))
            case let .rejected(reason): SettingNotice(kind: .warning, text: Text(verbatim: reason))
            case nil: EmptyView()
            }
        }
    }

    private var path: String {
        settings.karaokeCacheDirectoryPath ?? InstrumentalCacheLocation.defaultDirectory()?.path ?? ""
    }

    private func change(to url: URL?) {
        Task {
            outcome = switch await settings.changeKaraokeCacheDirectory?(url) {
            case .moved, .none: nil
            case .freshStart: .freshStart
            case .failed: .failed
            case let .rejected(reason): .rejected(reason)
            }
        }
    }
}

// MARK: - Space

private struct KaraokeLimitSetting: View {
    @Environment(AppSettings.self) private var settings

    private static let sizes: [Int64] = [1 << 30, 2 << 30, 5 << 30, 10 << 30]

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(
            setting: .karaokeLimit,
            isOn: $settings.karaokePruneEnabled,
            identifier: "preferences.karaoke.limit"
        ) {
            if settings.karaokePruneEnabled {
                BesideOrBelow {
                    SettingDetail(PreferencesStrings.karaokeCacheCap)
                    SettingMenu(
                        label: PreferencesStrings.karaokeCacheCap,
                        selection: $settings.karaokeCacheCapBytes,
                        choices: Self.sizes.map { .init($0, verbatim: $0.formatted(.byteCount(style: .binary))) },
                        identifier: "preferences.karaoke.limitSize"
                    )
                }
            }
        }
        .onChange(of: settings.karaokePruneEnabled) { _, _ in apply() }
        .onChange(of: settings.karaokeCacheCapBytes) { _, _ in apply() }
    }

    private func apply() {
        settings.onKaraokeCacheLimitsChanged?(settings.karaokePruneEnabled, settings.karaokeCacheCapBytes)
    }
}

private struct KaraokeSpaceSetting: View {
    @Environment(AppSettings.self) private var settings
    @State private var bytes: Int64 = 0
    @State private var isClearing = false

    var body: some View {
        SettingRow(.karaokeSpace, state: Text(verbatim: bytes.formatted(.byteCount(style: .file)))) {
            MetalButton(PreferencesStrings.karaokeClearCache, action: clear)
                .disabled(isClearing || bytes == 0)
                .accessibilityIdentifier("preferences.karaoke.clear")
        }
        .task { await measure() }
    }

    private func measure() async {
        bytes = await settings.karaokeCacheByteSize?() ?? 0
    }

    private func clear() {
        isClearing = true
        Task {
            try? await settings.clearKaraokeCache?()
            await measure()
            isClearing = false
        }
    }
}
