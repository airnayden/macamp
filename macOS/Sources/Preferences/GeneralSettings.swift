// GeneralSettings — language, the menu bar, updates, and what the app is made of.
import DesignSystem
import SwiftUI

struct GeneralSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        // First: somebody who cannot read the current language needs the shortest way to it.
        LanguageSetting(defaults: settings.defaults)
        SettingSwitch(.menuBarPlayer, isOn: $settings.showsMenuBarPlayer, identifier: "preferences.general.menuBar")
        UpdateSetting()
        AboutSetting()
    }
}

/// The language the interface is drawn in, from the next launch on: macOS reads it once,
/// when an app starts.
///
/// The choice is mirrored in `@State` because the stored one is a `UserDefaults` value that
/// nothing observes, and the store comes in through `init` so that the mirror is right in
/// the very first frame. Do not write `Binding<AppLanguage?>(get:set:)` here: it crashes the
/// compiler of Xcode 26.5 without a word.
private struct LanguageSetting: View {
    @State private var language: AppLanguage?
    @State private var needsRelaunch = false
    @State private var relaunchFailed = false

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        _language = State(initialValue: AppLanguageOverride.current(in: defaults))
    }

    var body: some View {
        SettingRow(.language) {
            SettingMenu(
                label: PreferencesStrings.language,
                selection: $language,
                choices: [.init(nil, PreferencesStrings.languageSystem)]
                    // Each language by its own name, which is not this app's to translate.
                    + AppLanguage.allCases.map { .init($0, verbatim: $0.endonym) },
                identifier: "preferences.general.languagePicker"
            )
        } below: {
            if needsRelaunch {
                MetalButton(PreferencesStrings.languageRelaunch) {
                    relaunchFailed = !AppLanguageOverride.relaunch()
                }
                .help(Text(PreferencesStrings.languageRelaunchHelp))
                .accessibilityIdentifier("preferences.general.languageRelaunchButton")
            }
            if relaunchFailed {
                SettingNotice(kind: .warning, text: Text(PreferencesStrings.languageRelaunchFailed))
                    .accessibilityIdentifier("preferences.general.languageRelaunchFailed")
            }
        }
        .onChange(of: language) { _, chosen in
            AppLanguageOverride.apply(chosen, in: defaults)
            relaunchFailed = false
            needsRelaunch = true
        }
    }
}

private struct UpdateSetting: View {
    @Environment(AppSettings.self) private var settings
    @Environment(UpdaterModel.self) private var updater

    var body: some View {
        @Bindable var settings = settings
        SettingRow(.updates) {
            HiFiSegments(PreferencesStrings.updateChannel, selection: $settings.updateChannel, choices: [
                .init(.stable, PreferencesStrings.updateChannelStable, identifier: "preferences.updates.stable"),
                .init(.beta, PreferencesStrings.updateChannelBeta, identifier: "preferences.updates.beta"),
            ])
        } below: {
            BesideOrBelow {
                SettingDetail(PreferencesStrings.updatesAutomatic)
                MetalButton(PreferencesStrings.checkForUpdates, action: updater.checkForUpdates)
                    .disabled(!updater.canCheckForUpdates)
                    .help(Text(PreferencesStrings.checkForUpdatesHelp))
                    .accessibilityIdentifier("preferences.updates.checkButton")
            }
        }
    }
}

/// The version, the licence and where the source lives, which the GPL asks to be shown. The
/// notice comes from `NSHumanReadableCopyright` (macOS/Project.swift), as the About window's.
private struct AboutSetting: View {
    @State private var showsParts = false

    var body: some View {
        SettingRow(.about, state: Text(verbatim: "MacAMP \(version)")) {
            MetalButton(SettingsStrings.openSource) { showsParts = true }
                .accessibilityIdentifier("acknowledgments.open")
        } below: {
            if let notice = Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String {
                SettingDetail(Text(verbatim: notice))
                    .textSelection(.enabled)
                    .accessibilityIdentifier("acknowledgments.legalNotice")
            }
        }
        .sheet(isPresented: $showsParts) { OpenSourceSheet() }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }
}

/// The open source parts this build has inside, and their licences.
private struct OpenSourceSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MetalSheet(title: PreferencesStrings.tabAcknowledgments, width: 540) {
            AcknowledgmentsView(entries: parts)
                .frame(height: 420)
        } keys: {
            MetalButton(MacAMPStrings.playerClose, isMain: true) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("acknowledgments.close")
        }
    }

    private var parts: [Acknowledgment] {
        var items = Acknowledgments.core + Acknowledgments.macOS
        #if MACAMP_PROJECTM
            items += Acknowledgments.projectM
        #endif
        return items
    }
}
