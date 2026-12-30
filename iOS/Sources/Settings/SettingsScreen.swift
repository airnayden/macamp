// SettingsScreen — how MacAMP looks, how it sounds, and what it may look up.
//
// Every row changes the real thing at once. The parts are cards of dark glass on the artwork,
// so that what is set for the look can be seen behind them while it is set.
import DesignSystem
import SwiftUI
import ViewModels
import Visualizer

struct SettingsScreen: View {
    /// Goes up when the tab is tapped while it is open: back to the start.
    var popSignal = 0

    @Environment(AppEnvironment.self) private var environment
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                ScreenTitle(MacAMPStrings.settingsTitle) {}
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        LookSettings()
                        SoundSettings()
                        LibrarySettings()
                        AboutSettings()
                    }
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, ScreenLayout.edge)
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
            }
            .onStage()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SettingsPage.self) { _ in
                AcknowledgmentsView()
                    .onStage()
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { environment.equalizer.loadPresets() }
        .onChange(of: popSignal) { path = NavigationPath() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings")
    }
}

private enum SettingsPage: Hashable {
    case acknowledgments
}

// MARK: - Look

private struct LookSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var settings = settings
        SettingsPart(MacAMPStrings.settingsLook) {
            StackedSetting(title: SettingsStrings.theme, detail: SettingsStrings.themeDetail) {
                HiFiSegments(SettingsStrings.theme, selection: $settings.themePreset, choices: [
                    .init(.macAMP, SettingsStrings.themeNeon, identifier: "settings.theme.neon"),
                    .init(.tube, SettingsStrings.themeTube, identifier: "settings.theme.tube"),
                ], inset: 6, height: 46, fillsWidth: true)
            }
            SettingsLine()
            if settings.themePreset != .tube {
                StackedSetting(title: SettingsStrings.appearance, detail: SettingsStrings.appearanceDetail) {
                    HiFiSegments(SettingsStrings.appearance, selection: $settings.appearance, choices: [
                        .init(.dark, SettingsStrings.night, identifier: "settings.appearance.dark"),
                        .init(.light, SettingsStrings.day, identifier: "settings.appearance.light"),
                        .init(.system, SettingsStrings.automatic, identifier: "settings.appearance.system"),
                    ], inset: 6, height: 46, fillsWidth: true)
                }
                SettingsLine()
            }
            StackedSetting(title: SettingsStrings.artwork, detail: SettingsStrings.artworkDetail) {
                HStack(spacing: 14) {
                    HiFiFader(
                        value: $settings.artworkStrength,
                        step: 0.05,
                        label: SettingsStrings.artwork,
                        valueText: Text(settings.artworkStrength, format: .percent.precision(.fractionLength(0)))
                    )
                    .frame(height: 44)
                    Text(settings.artworkStrength, format: .percent.precision(.fractionLength(0)))
                        .words(15)
                        .monospacedDigit()
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .frame(minWidth: 48, alignment: .trailing)
                        .accessibilityHidden(true)
                }
            }
            SettingsLine()
            ChoiceSetting(
                title: NowPlayingStrings.timeOfNight,
                detail: SettingsStrings.timeOfNightDetail,
                selection: $settings.timeOfNight,
                chosen: Text(NowPlayingStrings.name(of: settings.timeOfNight))
            ) {
                ForEach(TimeOfNight.allCases, id: \.self) { Text(NowPlayingStrings.name(of: $0)).tag($0) }
            }
            if settings.themePreset != .tube {
                SettingsLine()
                SwitchSetting(
                    title: SettingsStrings.coverColours,
                    detail: SettingsStrings.coverColoursDetail,
                    isOn: $settings.usesCoverColours
                )
            }
            SettingsLine()
            SwitchSetting(
                title: SettingsStrings.musicLights,
                detail: SettingsStrings.musicLightsDetail,
                isOn: $settings.lightsFollowMusic
            )
            SettingsLine()
            SwitchSetting(
                title: SettingsStrings.meters,
                detail: SettingsStrings.metersDetail,
                isOn: $settings.showVisualizer
            )
        }
    }
}

// MARK: - Sound

private struct SoundSettings: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let equalizer = environment.equalizer
        let visualizer = environment.visualizer
        SettingsPart(NowPlayingStrings.sound) {
            StackedSetting(title: NowPlayingStrings.evenLoudness, detail: MacAMPStrings.settingsPlaybackFooter) {
                LoudnessSwitch()
            }
            SettingsLine()
            ChoiceSetting(
                title: MacAMPStrings.eqPreset,
                detail: SettingsStrings.presetDetail,
                selection: Binding(
                    get: { equalizer.selectedPresetName },
                    set: { if let name = $0 { equalizer.applyPreset(named: name) } }
                ),
                chosen: equalizer.selectedPresetName.map { Text(verbatim: $0) } ?? Text(MacAMPStrings.eqCustom)
            ) {
                if equalizer.selectedPresetName == nil { Text(MacAMPStrings.eqCustom).tag(String?.none) }
                ForEach(equalizer.presets, id: \.name) { Text(verbatim: $0.name).tag(Optional($0.name)) }
            }
            SettingsLine()
            ChoiceSetting(
                title: MacAMPStrings.settingsVisualizer,
                detail: SettingsStrings.visualizerDetail,
                selection: Binding(get: { visualizer.mode }, set: { visualizer.setMode($0) }),
                chosen: Text(MacAMPStrings.visualizerModeName(visualizer.mode))
            ) {
                ForEach(VisualizerMode.allCases, id: \.self) { Text(MacAMPStrings.visualizerModeName($0)).tag($0) }
            }
        }
    }
}

// MARK: - Library

private struct LibrarySettings: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var settings = settings
        let progress = environment.enrichmentViewModel
        SettingsPart(MacAMPStrings.tabLibrary) {
            SwitchSetting(
                title: MacAMPStrings.settingsAutoEnrich,
                detail: MacAMPStrings.settingsAutoEnrichFooter,
                isOn: $settings.autoEnrichOnImport
            )
            if progress.isRunning {
                SettingsLine()
                VStack(spacing: 10) {
                    HStack {
                        Text(MacAMPStrings.settingsEnriching)
                        Spacer()
                        Text(verbatim: progress.progressText).monospacedDigit()
                    }
                    .words(15)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    DeckGauge(share: progress.progressFraction)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - About

private struct AboutSettings: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        SettingsPart(MacAMPStrings.settingsAbout) {
            NavigationLink(value: SettingsPage.acknowledgments) {
                HStack {
                    Text(MacAMPStrings.settingsAcknowledgments)
                        .words(16, .semibold)
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            SettingsLine()
            HStack {
                Text(MacAMPStrings.settingsVersion)
                    .words(16, .semibold)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Spacer()
                Text(verbatim: version)
                    .words(16)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
}

#Preview {
    SettingsScreen()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
}
