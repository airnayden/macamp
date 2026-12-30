// IntelligenceConnectorConfigSheet — where a provider's address or key is entered.
//
// ONE sheet for both credential kinds, because they differ in exactly two places:
// which field is shown, and what the check button is called. Splitting it into an
// Ollama sheet and an API-key sheet would duplicate the header, the status row, the
// three-button footer and the whole commit path to express that difference.
//
// ── THE FIELDS BIND TO THE MODEL'S DRAFT, NEVER TO A STORE ─────────────────────
//
// `$model.draft` is a property nothing observes. Binding a field at
// `settings.ollamaHost` instead would write through `didSet` on every keystroke and
// rebuild the entire assistant graph each time — see
// ``IntelligenceConnectorConfigModel``. Save is the only path from here to
// `AppSettings` or the Keychain, and Cancel simply drops the model.
//
// ── THE CONSENT SHEET IS NESTED HERE, NOT PRESENTED BESIDE THIS ONE ────────────
//
// A provider that would send anything over a network discloses its payload before
// its FIRST save. That sheet is presented from this view, so declining leaves this
// one standing with the draft intact; a sibling presenter in the provider section
// would race this sheet's own dismiss and drop the draft on a decline.
//
// Save is still the only commit path either way: ``IntelligenceConnectorConfigModel``
// `save()` re-checks consent itself, so this view choosing not to ask would refuse
// the write rather than perform it silently.
//
// ── THE STATUS LINE REUSES THE PROVIDER SECTION'S VOCABULARY ───────────────────
//
// A finished check is a `ConnectorStatus`, rendered through
// `PreferencesStrings.connectorStatusMessage(_:)` — the SAME mapping the status row
// two lines up the pane uses. So "this key was rejected" is worded identically in
// both places, and a new status case is one edit, not two.
//
// Provider names and the stock server address are BRANDS and machine addresses:
// rendered `Text(verbatim:)`. Every word the app itself says comes from
// `PreferencesStrings`.
import AIConnectorKit
import DesignSystem
import SwiftUI

/// Where a provider's address or key is typed, checked and saved.
struct IntelligenceConnectorConfigSheet: View {
    /// Run after a commit so the page re-probes with the credential just saved —
    /// the Keychain is read at call time, so no relaunch and no rebuild is needed.
    let onCommit: @MainActor () async -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var model: IntelligenceConnectorConfigModel
    @State private var isCommitting = false
    @State private var consenting: IntelligenceConsentDisclosure?

    /// `@MainActor` because ``IntelligenceConnectorConfigModel`` is: SwiftUI forms
    /// this view inside `body`, and a non-`@Sendable` closure there carries the
    /// main actor with it, so the seeding is safe and the annotation is what says so.
    @MainActor
    init(
        configuration: IntelligenceConnectorConfiguration,
        settings: AppSettings,
        onCommit: @escaping @MainActor () async -> Void
    ) {
        self.onCommit = onCommit
        _model = State(initialValue: .live(configuration: configuration, settings: settings))
    }

    var body: some View {
        MetalSheet(
            title: Text(verbatim: configuration.displayName),
            message: Text(PreferencesStrings.connectorConfigSubtitle),
            width: 460,
            identifier: identifier("sheet")
        ) {
            VStack(alignment: .leading, spacing: 16) {
                switch configuration.credential {
                case .host: hostFields
                case .apiKey: keyField
                }
                checkRow
            }
        } keys: {
            removeButton
            Spacer(minLength: 0)
            MetalButton(PreferencesStrings.connectorConfigCancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier(identifier("cancelButton"))
            saveButton
        }
        .disabled(isCommitting)
        .task { await model.prepare() }
        .sheet(item: $consenting, content: consentSheet)
    }

    private var configuration: IntelligenceConnectorConfiguration {
        model.configuration
    }

    /// Built from the connector id so two providers never collide.
    private func identifier(_ element: String) -> String {
        "intelligence.connectorConfig.\(configuration.id).\(element)"
    }
}

// MARK: - Fields

private extension IntelligenceConnectorConfigSheet {
    /// The placeholder is the connector's OWN default address — data, not copy, so
    /// it is verbatim and always matches what an empty field actually resolves to.
    @ViewBuilder
    var hostFields: some View {
        NamedField(name: PreferencesStrings.connectorConfigHostLabel) {
            GlassField(
                name: Text(PreferencesStrings.connectorConfigHostLabel),
                text: $model.draft,
                prompt: Text(verbatim: OllamaConnector.defaultHost.absoluteString),
                isFirst: true,
                identifier: identifier("hostField")
            )
            SettingDetail(PreferencesStrings.connectorConfigHostCaption)
        }
        if model.supportsOptionalAPIKey { optionalKeyField }
    }

    /// The OPTIONAL bearer beneath the address.
    ///
    /// Empty on appear, always — the stored key is never read back into a
    /// `SecureField`, and here an empty field additionally means "leave whatever is
    /// saved alone" rather than "clear it". Removing a key is the Remove button.
    var optionalKeyField: some View {
        NamedField(name: PreferencesStrings.connectorConfigOptionalKeyLabel) {
            GlassField(
                name: Text(PreferencesStrings.connectorConfigOptionalKeyLabel),
                text: $model.secretDraft,
                prompt: Text(PreferencesStrings.connectorConfigOptionalKeyPrompt),
                isSecret: true,
                identifier: identifier("optionalKeyField")
            )
            if model.hasStoredSecret { SettingDetail(PreferencesStrings.connectorConfigKeyStored) }
            SettingDetail(PreferencesStrings.connectorConfigOptionalKeyCaption)
        }
    }

    /// Empty on appear, ALWAYS: the stored key is never read back into a
    /// `SecureField`. The caption is what tells the listener one is already saved.
    var keyField: some View {
        NamedField(name: PreferencesStrings.connectorConfigKeyLabel) {
            GlassField(
                name: Text(PreferencesStrings.connectorConfigKeyLabel),
                text: $model.draft,
                prompt: Text(PreferencesStrings.connectorConfigKeyPrompt),
                isSecret: true,
                isFirst: true,
                identifier: identifier("keyField")
            )
            if model.hasStoredSecret { SettingDetail(PreferencesStrings.connectorConfigKeyStored) }
            SettingDetail(PreferencesStrings.connectorConfigKeyCaption)
        }
    }
}

// MARK: - Checking

private extension IntelligenceConnectorConfigSheet {
    var isHostCredential: Bool {
        configuration.credential == .host
    }

    var checkRow: some View {
        BesideOrBelow {
            ConnectorStatusLine(
                text: checkMessage,
                state: checkState,
                identifier: identifier("status")
            )
            MetalButton(
                isHostCredential ? PreferencesStrings.connectorConfigTest : PreferencesStrings.connectorConfigValidate
            ) {
                Task { await model.validate() }
            }
            .disabled(model.validation == .checking || !model.canSave)
            .help(Text(
                isHostCredential
                    ? PreferencesStrings.connectorConfigTestHelp
                    : PreferencesStrings.connectorConfigValidateHelp
            ))
            .accessibilityIdentifier(identifier(isHostCredential ? "testButton" : "validateButton"))
        }
    }

    var checkMessage: LocalizedStringResource {
        switch model.validation {
        case .idle: PreferencesStrings.connectorConfigCheckIdle
        case .checking: PreferencesStrings.intelligenceConnectorChecking
        case let .finished(status): PreferencesStrings.connectorStatusMessage(status)
        }
    }

    var checkState: ConnectorStatusLine.State {
        switch model.validation {
        case .idle: .unknown
        case .checking: .checking
        case let .finished(status): status.isReady ? .ready : .failed
        }
    }
}

// MARK: - Saving

private extension IntelligenceConnectorConfigSheet {
    var removeButton: some View {
        MetalButton(PreferencesStrings.connectorConfigRemove) {
            commit { await model.remove() }
        }
        .disabled(!model.canRemove)
        .help(Text(
            isHostCredential
                ? PreferencesStrings.connectorConfigRemoveHostHelp
                : PreferencesStrings.connectorConfigRemoveKeyHelp
        ))
        .accessibilityIdentifier(identifier("removeButton"))
    }

    /// Save either commits or asks first — it never does both, and it never
    /// commits behind the disclosure.
    var saveButton: some View {
        MetalButton(PreferencesStrings.connectorConfigSave, isMain: true) {
            if model.requiresConsent {
                consenting = model.disclosure
            } else {
                commit { await model.save() }
            }
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!model.canSave)
        .accessibilityIdentifier(identifier("saveButton"))
    }

    /// Accepting records the consent and commits in one step, so the single
    /// confirmation does what its label promises. Declining clears nothing but the
    /// nested sheet: no consent, no write, and this sheet is still standing.
    func consentSheet(_ disclosure: IntelligenceConsentDisclosure) -> some View {
        IntelligenceConsentSheet(disclosure: disclosure) {
            consenting = nil
            commit {
                model.grantConsent()
                await model.save()
            }
        }
    }

    /// Runs one commit, refreshes the page, then closes. `isCommitting` disables
    /// the keys meanwhile so a second click cannot start a competing write.
    func commit(_ work: @escaping @MainActor () async -> Void) {
        guard !isCommitting else { return }
        isCommitting = true
        Task {
            await work()
            await onCommit()
            isCommitting = false
            dismiss()
        }
    }
}

// MARK: - Status

/// Whether a provider answers: a lamp and the reason.
struct ConnectorStatusLine: View {
    enum State { case unknown, checking, ready, failed }

    let text: LocalizedStringResource
    let state: State
    let identifier: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            lamp
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle((state == .failed ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
        }
    }

    @ViewBuilder
    private var lamp: some View {
        switch state {
        case .checking:
            ProgressView().controlSize(.mini).accessibilityHidden(true)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .accessibilityHidden(true)
        case .ready, .unknown:
            HiFiLamp(isOn: state == .ready)
        }
    }
}

#Preview {
    IntelligenceConnectorConfigSheet(
        configuration: IntelligenceConnectorConfiguration(
            id: AnthropicConnector.connectorID,
            displayName: "Anthropic Claude",
            credential: .apiKey
        ),
        settings: .preview
    ) {}
        .designTokens(.standard)
}
