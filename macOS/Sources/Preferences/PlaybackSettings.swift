// PlaybackSettings — how songs follow each other, how loud they are and where they are heard.
//
// The equalizer and the balance are turned while listening, so they have a screen of their
// own (Sound). What is on both screens is the same setting twice, not two of them.
import DesignSystem
import DSP
import Persistence
import Services
import SwiftUI
import ViewModels

struct PlaybackSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        @Bindable var settings = settings
        SettingRow(.evenLoudness) { EvenLoudnessChoice() }
        LoudnessSetting()
        SettingSwitch(.noGaps, isOn: $settings.gaplessEnabled, identifier: "playback.gapless")
        CrossfeedSetting(model: environment.crossfeed)
        OutputSetting(router: environment.outputRouting)
        MatchFileSetting(router: environment.outputRouting)
        StartPresetSetting()
        SettingRow(.sound) {
            MetalButton(SettingsStrings.openSound) { nav.detour = .sound }
                .accessibilityIdentifier("playback.openSound")
        }
    }
}

/// By album, by song, or not at all. The engine is told at once.
struct EvenLoudnessChoice: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var settings = settings
        HiFiSegments(SettingsStrings.evenLoudness, selection: $settings.replayGainMode, choices: [
            .init(.album, SettingsStrings.evenLoudnessAlbum, identifier: "playback.replayGain.album"),
            .init(.track, SettingsStrings.evenLoudnessSong, identifier: "playback.replayGain.track"),
            .init(.off, PreferencesStrings.replayGainOff, identifier: "playback.replayGain.off"),
        ])
        .onChange(of: settings.replayGainMode) { _, mode in environment.equalizer.setReplayGainMode(mode) }
    }
}

// MARK: - Loudness

/// Measures how loud every song is. Nothing runs unless asked for.
///
/// It speaks of songs "measured", never of a pass being complete: a file that cannot be read
/// is tried again by every pass and never counted, so this may stay below all of them.
private struct LoudnessSetting: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var asksForAll = false

    var body: some View {
        let model = environment.loudness.scan
        SettingRow(.measureLoudness, state: Text(LoudnessStrings.caption)) {
            EmptyView()
        } below: {
            if model.isRunning {
                SettingProgress(
                    title: LoudnessStrings.running,
                    counter: Text(verbatim: model.progressText),
                    fraction: model.progressFraction,
                    song: model.currentTrack,
                    isPaused: model.isPaused,
                    prefix: "playback.loudness",
                    onPause: { model.pause() },
                    onResume: { model.resume() },
                    onStop: { model.stop() }
                )
            } else {
                MeasuredShare(
                    fraction: model.analyzedFraction,
                    words: model.analyzableTrackCount > 0
                        ? SettingsStrings.measured(count: model.analyzedTrackCount, total: model.analyzableTrackCount)
                        : LoudnessStrings.empty,
                    identifier: "playback.loudnessCoverage"
                ) {
                    MetalButton(SettingsStrings.measureAgain) { asksForAll = true }
                        .help(Text(LoudnessStrings.rescanHelp))
                        .accessibilityIdentifier("playback.loudnessRescan")
                    MetalButton(SettingsStrings.measureRest) { model.start() }
                        .help(Text(LoudnessStrings.scanHelp))
                        .accessibilityIdentifier("playback.loudnessScan")
                }
            }
            if model.failedCount > 0 {
                SettingNotice(kind: .info, text: Text(LoudnessStrings.skipped(count: model.failedCount)))
            }
        }
        .task { await model.refreshCoverage() }
        .confirmationDialog(Text(LoudnessStrings.rescanConfirmTitle), isPresented: $asksForAll) {
            Button(role: .destructive) { model.rescanAll() } label: { Text(LoudnessStrings.rescanConfirmAction) }
                .accessibilityIdentifier("playback.loudnessRescanConfirm")
            Button(role: .cancel) {} label: { Text(LoudnessStrings.cancel) }
                .accessibilityIdentifier("playback.loudnessRescanCancel")
        } message: {
            Text(LoudnessStrings.rescanConfirmMessage)
        }
    }
}

/// How much of the library has been measured, and the keys to go on with it.
struct MeasuredShare<Keys: View>: View {
    let fraction: Double
    let words: LocalizedStringResource
    let identifier: String
    @ViewBuilder var keys: Keys

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            SegmentBar(fraction: fraction).accessibilityHidden(true)
            BesideOrBelow {
                SettingDetail(words).accessibilityIdentifier(identifier)
                HStack(spacing: 8) { keys }
            }
        }
    }
}

// MARK: - Crossfeed

/// The faders show the stored pair the way the engine would take it, so a value from outside
/// their range cannot put a handle where there is nothing. "In effect" comes from the engine
/// itself: it can differ from the faders, and says so when nothing is in the path at all.
private struct CrossfeedSetting: View {
    @Bindable var model: CrossfeedSettingsModel

    var body: some View {
        SettingSwitch(
            setting: .crossfeed,
            isOn: $model.preferences.isEnabled,
            identifier: "playback.crossfeedToggle"
        ) {
            if model.preferences.isEnabled {
                BesideOrBelow {
                    SettingDetail(PreferencesStrings.crossfeedPreset)
                    SettingMenu(
                        label: PreferencesStrings.crossfeedPreset,
                        selection: $model.preferences.preset,
                        choices: [
                            .init(.default, PreferencesStrings.crossfeedPresetDefault),
                            .init(.cmoy, PreferencesStrings.crossfeedPresetCmoy),
                            .init(.jmeier, PreferencesStrings.crossfeedPresetJmeier),
                            .init(.custom, PreferencesStrings.crossfeedPresetCustom),
                        ],
                        identifier: "playback.crossfeedPreset"
                    )
                }
                if model.preferences.preset == .custom { faders }
                SettingFact(title: PreferencesStrings.crossfeedInEffect) { inEffect }
                    .accessibilityIdentifier("playback.crossfeedInEffect")
            }
        }
    }

    @ViewBuilder
    private var faders: some View {
        let level = model.preferences.customLevel
        SettingFader(
            title: PreferencesStrings.crossfeedCutFrequency,
            value: Binding(get: { level.cutFrequency }, set: { model.preferences.customCutFrequency = $0 }),
            range: CrossfeedLevel.cutFrequencyRange,
            step: 10,
            shown: PreferencesStrings.crossfeedFrequencyValue(Self.written(level.cutFrequency, digits: 0)),
            identifier: "playback.crossfeedCutFrequency"
        )
        .help(Text(PreferencesStrings.crossfeedCutFrequencyHelp))
        SettingFader(
            title: PreferencesStrings.crossfeedFeed,
            value: Binding(get: { level.feedDB }, set: { model.preferences.customFeedDB = $0 }),
            range: CrossfeedLevel.feedRange,
            step: 0.1,
            shown: PreferencesStrings.crossfeedFeedValue(Self.written(level.feedDB, digits: 1)),
            identifier: "playback.crossfeedFeed"
        )
        .help(Text(PreferencesStrings.crossfeedFeedHelp))
    }

    @ViewBuilder
    private var inEffect: some View {
        if let level = model.programmedLevel {
            Text(PreferencesStrings.crossfeedLevelValue(
                frequency: Self.written(level.cutFrequency, digits: 0),
                feed: Self.written(level.feedDB, digits: 1)
            ))
            .monospacedDigit()
        } else {
            Text(PreferencesStrings.crossfeedNotInPath)
        }
    }

    private static func written(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)))
    }
}

// MARK: - Output

/// Where the music is heard. The choice goes through the router, which stores it, retargets
/// the device and moves the engine over.
struct OutputMenu: View {
    let router: OutputRoutingModel

    var body: some View {
        SettingMenu(
            label: PreferencesStrings.outputDevice,
            selection: Binding(
                get: { router.snapshot.selectedUID },
                set: { uid in Task { await router.select(uid: uid) } }
            ),
            choices: choices,
            identifier: "output.devicePicker"
        )
        .help(Text(PreferencesStrings.outputDeviceHelp))
    }

    /// A device that was unplugged keeps its place, marked as missing: plugging it back in
    /// brings the sound back to it without another choice. Devices go by their UID, which
    /// survives that, and never by the number the system gives them for a while.
    private var choices: [SettingMenu<String?>.Choice] {
        var result: [SettingMenu<String?>.Choice] = [.init(nil, PreferencesStrings.outputDeviceSystemDefault)]
        result += router.snapshot.devices.map { .init($0.uid, verbatim: $0.name) }
        if router.snapshot.hasUnavailableSelection, let uid = router.snapshot.selectedUID {
            result.append(.init(uid, PreferencesStrings.outputDeviceUnavailable(router.selectedDeviceName ?? uid)))
        }
        return result
    }
}

private struct OutputSetting: View {
    let router: OutputRoutingModel

    var body: some View {
        SettingRow(.output) {
            OutputMenu(router: router)
        } below: {
            if router.snapshot.hasUnavailableSelection {
                SettingNotice(kind: .warning, text: Text(PreferencesStrings.outputDeviceMissingCaption))
                    .accessibilityIdentifier("output.deviceMissingNotice")
            }
            // Not what was chosen but what is heard: the two differ while a device is away.
            SettingFact(title: PreferencesStrings.outputDevice) {
                if let name = router.activeDevice?.name {
                    Text(verbatim: name)
                } else {
                    Text(PreferencesStrings.outputCurrentUnknown)
                }
            }
            .accessibilityIdentifier("output.currentDevice")
        }
    }
}

private struct MatchFileSetting: View {
    let router: OutputRoutingModel

    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(
            setting: .matchFile,
            isOn: $settings.output.autoSampleRate,
            identifier: "output.autoSampleRateToggle"
        ) {
            SettingFact(title: PreferencesStrings.outputCurrentRate) {
                if let rate = router.nominalRate, rate > 0 {
                    Text(PreferencesStrings.outputSampleRateValue(
                        (rate / 1000).formatted(.number.precision(.fractionLength(0 ... 1)))
                    ))
                } else {
                    Text(PreferencesStrings.outputCurrentUnknown)
                }
            }
            .accessibilityIdentifier("output.currentRate")
        }
        .task { await router.refreshNominalRate() }
    }
}

private struct StartPresetSetting: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var settings = settings
        SettingRow(.startPreset) {
            SettingMenu(
                label: SettingsStrings.startPreset,
                selection: $settings.defaultEQPresetName,
                choices: environment.equalizer.presets.map { .init($0.name, verbatim: $0.name) },
                identifier: "playback.startPreset"
            )
        }
        .task { if environment.equalizer.presets.isEmpty { environment.equalizer.loadPresets() } }
        .onChange(of: settings.defaultEQPresetName) { _, name in environment.equalizer.applyPreset(named: name) }
    }
}
