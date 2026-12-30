// IntelligenceProviderSetting — choose who answers, and on which model.
//
// Two pickers over one probe. The connector picker writes
// `AppSettings.selectedConnectorID`; `AppEnvironment` reads that inside
// `withObservationTracking` and REBUILDS the assistant graph, so selecting a
// provider takes effect with no relaunch and — critically — with no `.onChange`
// here. This file contains none: the composition observes and
// the view only binds.
//
// The async work rides `.task(id: settings.selectedConnectorID)` instead. That
// starts on appear, restarts on every new selection, and cancels the outgoing
// probe — the three behaviours an `.onChange` pair would have to reproduce, and
// the reason the model needs no observation of its own.
//
// Provider and model names are BRANDS and provider-assigned identifiers ("Ollama",
// "llama3.2:latest"), so they are rendered `Text(verbatim:)`. Everything the app
// itself says goes through `PreferencesStrings`, including every one of the five
// `ConnectorStatus` cases — a machine token never reaches a label.
import AIConnectorBridge
import AIConnectorKit
import DesignSystem
import Services
import SwiftUI

struct IntelligenceProviderSetting: View {
    @Bindable var settings: AppSettings

    @Environment(AppEnvironment.self) private var environment

    @State private var provider = IntelligenceProviderModel()
    @State private var availability: AssistantAvailability?
    /// The connector whose setup sheet is up, driving `.sheet(item:)` directly —
    /// so the identity that decides which sheet is presented is the same one its
    /// accessibility identifiers and Keychain namespace are built from.
    @State private var configuring: IntelligenceConnectorConfiguration?

    var body: some View {
        SettingRow(.whoAnswers) {
            SettingMenu(
                label: SettingsStrings.whoAnswers,
                selection: $settings.selectedConnectorID,
                choices: connectors,
                identifier: "intelligence.connectorPicker"
            )
        } below: {
            if settings.intelligenceEnabled { status }
            if let selection = provider.selection { model(of: selection) }
        }
        .task(id: settings.selectedConnectorID) {
            await provider.reload(connectorID: settings.selectedConnectorID, registry: liveRegistry)
        }
        .task(id: settings.intelligenceEnabled) {
            availability = AssistantAvailabilityProbe.current(intelligenceEnabled: settings.intelligenceEnabled)
        }
        .sheet(item: $configuring, content: configSheet)
    }

    /// The registry the ladder actually routes through when the graph exists, so
    /// the menu cannot list a connector the assistant would not use. With the
    /// master switch off there is no graph, so an equivalent one is built for
    /// display — it reads no secret and performs no request until probed.
    private var liveRegistry: ConnectorRegistry {
        environment.intelligence?.connectors ?? AppEnvironment.makeConnectorRegistry(settings: settings)
    }

    /// Apple Intelligence is retired: `nil` now means "no provider", not the
    /// on-device model, so the entry is relabelled rather than removed.
    private var connectors: [SettingMenu<String?>.Choice] {
        let none: LocalizedStringResource = AppleIntelligenceRetirement.isRetired
            ? PreferencesStrings.intelligenceProviderNone
            : PreferencesStrings.intelligenceProviderDefault
        return [.init(nil, none)] + provider.registry.descriptors.map { .init($0.id, verbatim: $0.displayName) }
    }
}

// MARK: - Whether it answers

private extension IntelligenceProviderSetting {
    /// The tier in force: the chosen provider, or what answers when there is none.
    var tier: IntelligenceActiveTier? {
        IntelligenceActiveTier(availability: availability, selection: provider.selection)
    }

    @ViewBuilder
    var status: some View {
        if let tier {
            BesideOrBelow {
                VStack(alignment: .leading, spacing: 5) {
                    ConnectorStatusLine(
                        text: tier.message,
                        state: provider.selection?.isProbing == true ? .checking : tier.isHealthy ? .ready : .failed,
                        identifier: tier.connectorID.map { "intelligence.connectorStatus.\($0)" }
                            ?? "intelligence.availabilityStatus"
                    )
                    if tier.showsHeuristicFallbackNotice {
                        SettingDetail(PreferencesStrings.intelligenceStatusFallback)
                    }
                }
                if let selection = provider.selection { keys(selection, isReady: tier.isHealthy) }
            }
        }
    }

    func keys(_ selection: IntelligenceProviderModel.Selection, isReady: Bool) -> some View {
        HStack(spacing: 8) {
            if let configuration = configuration(for: selection) {
                MetalButton(PreferencesStrings.intelligenceConnectorConfigure) { configuring = configuration }
                    .help(Text(PreferencesStrings.intelligenceConnectorConfigureHelp))
                    .accessibilityIdentifier("intelligence.connectorConfigure")
            } else {
                // Absent, not disabled, for a provider with nothing to type: a subscription
                // is set up by signing in, so an inert "Set Up…" would promise a sheet that
                // does not exist.
                SubscriptionSignInKey(connectorID: selection.id, isSignedIn: isReady)
            }
            MetalButton(PreferencesStrings.intelligenceConnectorRefresh) {
                Task { await provider.reload(connectorID: selection.id, registry: liveRegistry) }
            }
            .disabled(selection.isProbing)
            .help(Text(PreferencesStrings.intelligenceConnectorRefreshHelp))
            .accessibilityIdentifier("intelligence.connectorRefresh")
        }
    }

    func configuration(for selection: IntelligenceProviderModel.Selection) -> IntelligenceConnectorConfiguration? {
        provider.registry.descriptor(id: selection.id)
            .flatMap(IntelligenceConnectorConfiguration.init(descriptor:))
    }

    /// A committed sheet re-probes explicitly rather than relying on
    /// `.task(id: settings.selectedConnectorID)`: saving a key writes the id that is
    /// ALREADY selected, so the task's identity does not change and it never re-runs.
    func configSheet(_ configuration: IntelligenceConnectorConfiguration) -> some View {
        IntelligenceConnectorConfigSheet(configuration: configuration, settings: settings) {
            await provider.reload(connectorID: settings.selectedConnectorID, registry: liveRegistry)
        }
    }
}

// MARK: - Its model

private extension IntelligenceProviderSetting {
    @ViewBuilder
    func model(of selection: IntelligenceProviderModel.Selection) -> some View {
        let listed = models(of: selection)
        BesideOrBelow {
            VStack(alignment: .leading, spacing: 4) {
                SettingWords(title: PreferencesStrings.intelligenceModelLabel, detail: nil)
                // `nil` and `[]` are different answers and say different things: nothing has
                // been listed yet, versus the provider genuinely offers none.
                if provider.reportedModels == nil {
                    SettingDetail(PreferencesStrings.intelligenceModelsUnknown)
                } else if provider.reportedModels?.isEmpty == true {
                    SettingDetail(PreferencesStrings.intelligenceModelsEmpty)
                }
            }
            SettingMenu(
                label: PreferencesStrings.intelligenceModelLabel,
                // The PER-CONNECTOR slot: model namespaces do not overlap, so switching
                // provider and back must never hand one a name it never had.
                selection: Binding(
                    get: { settings.selectedModel(for: selection.id) },
                    set: { settings.setSelectedModel($0, for: selection.id) }
                ),
                choices: [.init(nil, PreferencesStrings.intelligenceModelAutomatic)]
                    + listed.map { .init($0.id, verbatim: $0.displayName) },
                identifier: "intelligence.modelPicker"
            )
            .disabled(listed.isEmpty)
        }
    }

    /// What the last probe enumerated, plus the stored choice when the provider no
    /// longer lists it — dropping that row would silently show "Automatic" for a
    /// model the assistant is still being asked to use.
    func models(of selection: IntelligenceProviderModel.Selection) -> [ModelInfo] {
        let listed = provider.reportedModels ?? []
        guard let chosen = settings.selectedModel(for: selection.id),
              !listed.contains(where: { $0.id == chosen })
        else { return listed }
        return [ModelInfo(id: chosen)] + listed
    }
}

// MARK: - Signing in

/// The key for a provider that is set up by signing in rather than by typing.
///
/// Everything it names lives in `macOS/ExternalOAuth/`, so the flag is what lets this file —
/// which is under `Sources/` — mention that folder at all. Signing in has a presenter of its
/// own because it is a different act from saving a credential, not the same sheet with a
/// different field.
private struct SubscriptionSignInKey: View {
    let connectorID: String
    /// Somebody who is signed in comes back here to sign out.
    let isSignedIn: Bool

    #if MACAMP_EXTERNAL_OAUTH
        @State private var isSigningIn = false

        var body: some View {
            if connectorID == ExternalOAuthComposition.claudeConnectorID {
                key { ClaudeSignInSheet() }
            } else if connectorID == ExternalOAuthComposition.chatGPTConnectorID {
                key { ChatGPTSignInSheet() }
            }
        }

        private func key(@ViewBuilder sheet: @escaping () -> some View) -> some View {
            MetalButton(
                isSignedIn ? PreferencesStrings.intelligenceConnectorConfigure
                    : PreferencesStrings.intelligenceConnectorSignIn
            ) { isSigningIn = true }
                .help(Text(PreferencesStrings.intelligenceConnectorSignInHelp))
                .accessibilityIdentifier("intelligence.connectorSignIn")
                .sheet(isPresented: $isSigningIn, content: sheet)
        }
    #else
        var body: some View {
            EmptyView()
        }
    #endif
}
