// IntelligenceSettings — the Assistant page of the settings: whether it is there at all, who
// answers, what it may do, and which other programs take part.
//
// The files of this page start with "Intelligence" for a reason: a script checks everything
// of that name for network code, which none of it may have.
import AIConnectorKit
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct AssistantSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(.useAssistant, isOn: $settings.intelligenceEnabled, identifier: "intelligence.masterToggle")
        Group {
            IntelligenceProviderSetting(settings: settings)
            AbilitiesSetting(settings: settings)
            SettingSwitch(
                .pressPlay,
                isOn: $settings.assistantPlaybackControlEnabled,
                identifier: "intelligence.playbackControl.toggle"
            )
            IntelligenceWebSuggestionsSetting(settings: settings)
            TempoSetting()
            IntelligenceExternalAccessSetting(settings: settings)
            IntelligenceMCPServersSetting(settings: settings)
        }
        .disabled(!settings.intelligenceEnabled)
    }
}

// MARK: - What it may do

private struct AbilitiesSetting: View {
    @Bindable var settings: AppSettings

    var body: some View {
        SettingRow(.abilities) {
            EmptyView()
        } below: {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 210), spacing: 16, alignment: .topLeading)],
                alignment: .leading,
                spacing: 12
            ) {
                ability(.nlCreation, $settings.nlCreationEnabled)
                ability(.autoMixes, $settings.autoMixesEnabled)
                ability(.organization, $settings.organizationEnabled)
                ability(.rediscovery, $settings.rediscoveryEnabled)
                ability(.insights, $settings.insightsEnabled)
                ability(.hygiene, $settings.hygieneEnabled)
            }
        }
    }

    private func ability(_ bundle: AIFeatureBundle, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(bundle.title).font(.system(size: 13, weight: .semibold))
                SettingDetail(bundle.detail)
            }
        }
        .toggleStyle(HiFiCheckboxStyle())
        .pointingHandCursor()
        .accessibilityIdentifier("intelligence.bundleToggle.\(bundle.rawValue)")
    }
}

private extension AIFeatureBundle {
    var title: LocalizedStringResource {
        switch self {
        case .nlCreation: PreferencesStrings.intelligenceNLCreation
        case .autoMixes: SettingsStrings.abilityMixes
        case .organization: SettingsStrings.abilityTidy
        case .rediscovery: SettingsStrings.abilityRediscover
        case .insights: SettingsStrings.abilitySumUp
        case .hygiene: SettingsStrings.abilityCheck
        }
    }

    var detail: LocalizedStringResource {
        switch self {
        case .nlCreation: SettingsStrings.abilityDescribeDetail
        case .autoMixes: SettingsStrings.abilityMixesDetail
        case .organization: SettingsStrings.abilityTidyDetail
        case .rediscovery: SettingsStrings.abilityRediscoverDetail
        case .insights: SettingsStrings.abilitySumUpDetail
        case .hygiene: SettingsStrings.abilityCheckDetail
        }
    }
}

// MARK: - Tempo and energy

/// Measures how fast and how lively every song is. Nothing runs unless asked for, and nothing
/// can run while the assistant is off: the service that measures does not exist then.
private struct TempoSetting: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var asksForAll = false

    var body: some View {
        let model = environment.intelligence?.audioAnalysis
        SettingRow(.tempo, state: Text(PreferencesStrings.intelligenceAnalysisCaption)) {
            EmptyView()
        } below: {
            if let model, model.isRunning {
                progress(model)
            } else {
                share(model)
            }
            if let model, model.failedCount > 0 {
                SettingNotice(
                    kind: .info, text: Text(PreferencesStrings.intelligenceAnalysisSkipped(count: model.failedCount))
                )
            }
        }
        .task(id: model == nil) { await model?.refreshAnalyzedFraction() }
        .confirmationDialog(
            Text(PreferencesStrings.intelligenceAnalysisRescanConfirmTitle), isPresented: $asksForAll
        ) {
            Button(role: .destructive) { model?.reanalyzeAll() } label: {
                Text(PreferencesStrings.intelligenceAnalysisRescanConfirmAction)
            }
            .accessibilityIdentifier("intelligence.analysisRescanConfirm")
            Button(role: .cancel) {} label: { Text(PreferencesStrings.intelligenceAnalysisRescanCancel) }
                .accessibilityIdentifier("intelligence.analysisRescanCancel")
        } message: {
            Text(PreferencesStrings.intelligenceAnalysisRescanConfirmMessage)
        }
    }

    private func progress(_ model: AudioAnalysisViewModel) -> some View {
        SettingProgress(
            title: PreferencesStrings.intelligenceAnalysisRunning,
            counter: Text(verbatim: model.progressText),
            fraction: model.progressFraction,
            song: model.currentTrack,
            isPaused: model.isPaused,
            prefix: "intelligence.analysis",
            onPause: { model.pause() },
            onResume: { model.resume() },
            onStop: { model.stop() }
        )
    }

    private func share(_ model: AudioAnalysisViewModel?) -> some View {
        MeasuredShare(
            fraction: model?.analyzedFraction ?? 0,
            words: words(model),
            identifier: "intelligence.analysisCoverage"
        ) {
            MetalButton(SettingsStrings.measureAgain) { asksForAll = true }
                .help(Text(PreferencesStrings.intelligenceAnalysisRescanHelp))
                .accessibilityIdentifier("intelligence.analysisRescan")
            MetalButton(SettingsStrings.measureRest) { model?.start() }
                .help(Text(PreferencesStrings.intelligenceAnalysisStartHelp))
                .accessibilityIdentifier("intelligence.analysisStart")
        }
        .disabled(model == nil)
    }

    private func words(_ model: AudioAnalysisViewModel?) -> LocalizedStringResource {
        guard let model, model.analyzableTrackCount > 0 else { return PreferencesStrings.intelligenceAnalysisEmpty }
        return SettingsStrings.measured(count: model.analyzedTrackCount, total: model.analyzableTrackCount)
    }
}
