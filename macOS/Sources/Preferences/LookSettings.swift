// LookSettings — the picture, its light, and everything that moves.
import DesignSystem
import SwiftUI
import ViewModels
import Visualizer

struct LookSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        @Bindable var settings = settings
        @Bindable var nowPlaying = nav.nowPlaying
        SettingRow(.theme) {
            HiFiSegments(SettingsStrings.theme, selection: $settings.themePreset, choices: [
                .init(.macAMP, SettingsStrings.themeNeon, identifier: "preferences.look.theme.neon"),
                .init(.tube, SettingsStrings.themeTube, identifier: "preferences.look.theme.tube"),
            ])
        }
        // The tube look is always dark, and lit by its own wire.
        let isTube = settings.themePreset == .tube
        SettingRow(.appearance) {
            HiFiSegments(PreferencesStrings.appearance, selection: $settings.appearance, choices: [
                .init(.dark, SettingsStrings.night, identifier: "preferences.look.night"),
                .init(.light, SettingsStrings.day, identifier: "preferences.look.day"),
                .init(.system, SettingsStrings.sameAsMac, identifier: "preferences.look.system"),
            ])
            .disabled(isTube)
            .opacity(isTube ? 0.45 : 1)
        }
        ArtworkSetting()
        SettingRow(.timeOfNight) {
            HiFiSegments(
                SettingsStrings.timeOfNight,
                selection: $nowPlaying.timeOfNight,
                choices: TimeOfNight.allCases.map {
                    .init($0, NowPlayingStrings.name(of: $0), identifier: "preferences.look.time.\($0.rawValue)")
                }
            )
        }
        SettingSwitch(.coverColours, isOn: $settings.usesCoverColours)
            .disabled(isTube)
        SettingSwitch(.musicLights, isOn: $settings.lightsFollowMusic)
        SettingSwitch(.dimming, isOn: $settings.dimsWhileBrowsing)
        SettingSwitch(.idleDrive, isOn: $settings.drivesWhenIdle)
        SettingSwitch(.meters, isOn: $settings.showVisualizer)
        SettingRow(.visualizerStart) {
            SettingMenu(
                label: SettingsStrings.visualizerStart,
                selection: $settings.defaultVisualizerMode,
                choices: VisualizerMode.allCases.map { .init($0, VisualizerStrings.modeName($0)) },
                identifier: "preferences.look.visualizer"
            )
        }
        .onChange(of: settings.defaultVisualizerMode) { _, mode in environment.visualizer.setMode(mode) }
    }
}

private struct ArtworkSetting: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var settings = settings
        let share = Text(settings.artworkStrength, format: .percent.precision(.fractionLength(0)))
        SettingRow(.artwork) {
            EmptyView()
        } below: {
            HStack(spacing: 12) {
                Text(SettingsStrings.artworkPlain)
                HiFiFader(
                    value: $settings.artworkStrength,
                    step: 0.01,
                    label: SettingsStrings.artwork,
                    valueText: share
                )
                .accessibilityIdentifier("preferences.look.artwork")
                Text(SettingsStrings.artworkFull)
                share
                    .font(tokens.display(14))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .frame(width: 48, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        }
    }
}
