// IntelligenceWebSuggestionsSetting — the switch, the disclosure, and the two keys
// that are allowed to be absent.
//
// ── THE VIEW HOLDS NO POLICY ─────────────────────────────────────────────────
//
// Whether the switch may move, whether the disclosure appears, and whether a typed
// key is worth committing are all ``WebSuggestionsSectionModel``'s. This file
// positions and paints. The switch's binding setter is one call into the model, so
// a second control added here later cannot bypass the consent gate.
//
// ── THE KEY FIELDS COMMIT ON A BUTTON, NEVER ON A KEYSTROKE ──────────────────
//
// A `SecureField` bound straight at a `SecretStore` performs a Keychain write per
// character. The draft lives in the model, which nothing observes but these views,
// and reaches the Keychain only from Save (or Return). The same rule
// ``IntelligenceConnectorConfigModel`` documents at length.
import DesignSystem
import SwiftUI

struct IntelligenceWebSuggestionsSetting: View {
    @Bindable var settings: AppSettings

    @State private var model: WebSuggestionsSectionModel
    @State private var showsKeys = false

    @MainActor
    init(settings: AppSettings) {
        self.settings = settings
        _model = State(initialValue: .live(settings: settings))
    }

    var body: some View {
        SettingSwitch(setting: .webMusic, isOn: isOn, identifier: "intelligence.webSuggestions.toggle") {
            MetalButton(SettingsStrings.webMusicKeys) { showsKeys = true }
                .accessibilityIdentifier("intelligence.webSuggestions.keys")
        }
        .task { await model.refreshStoredKeys() }
        .sheet(item: $model.consenting) { disclosure in
            IntelligenceWebSuggestionsConsentSheet(
                disclosure: disclosure,
                onAccept: { model.acceptConsent() },
                onDecline: { model.declineConsent() }
            )
        }
        .sheet(isPresented: $showsKeys) { WebSuggestionsKeysSheet(model: model) }
    }

    /// Switching ON without the disclosure on file OFFERS it and writes nothing;
    /// the sheet's accept handler is the only thing that flips either record.
    /// Switching OFF is unconditional and immediate.
    private var isOn: Binding<Bool> {
        Binding(
            get: { settings.webSuggestionsEnabled },
            set: { model.setEnabled($0) }
        )
    }
}

// MARK: - Keys

private struct WebSuggestionsKeysSheet: View {
    let model: WebSuggestionsSectionModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MetalSheet(
            title: PreferencesStrings.webSuggestionsKeysHeading,
            message: PreferencesStrings.webSuggestionsKeysCaption,
            width: 460,
            identifier: "intelligence.webSuggestions.keysSheet"
        ) {
            VStack(alignment: .leading, spacing: 18) {
                WebSuggestionsKey(
                    model: model, slot: .search, providerName: WebSuggestionsDisclosure.live.searchProviderName
                )
                WebSuggestionsKey(
                    model: model, slot: .video, providerName: WebSuggestionsDisclosure.live.videoProviderName
                )
                if model.didFailToStoreKey {
                    SettingNotice(kind: .warning, text: Text(PreferencesStrings.webSuggestionsKeyFailed))
                }
            }
        } keys: {
            MetalButton(PreferencesStrings.intelligenceConnectorSignInDone, isMain: true) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("intelligence.webSuggestions.keysDone")
        }
    }
}

private struct WebSuggestionsKey: View {
    let model: WebSuggestionsSectionModel
    let slot: WebSuggestionsKeySlot
    /// The provider's own name. A BRAND: never localized, only interpolated.
    let providerName: String

    var body: some View {
        NamedField(name: name) {
            HStack(spacing: 8) {
                GlassField(
                    name: Text(name),
                    text: draft,
                    isSecret: true,
                    identifier: "intelligence.webSuggestions.keyField.\(slot.rawValue)",
                    onSubmit: save
                )
                MetalButton(PreferencesStrings.webSuggestionsSaveKey, action: save)
                    .disabled(!model.canSaveKey(for: slot))
                    .help(Text(PreferencesStrings.webSuggestionsSaveKeyHelp))
                    .accessibilityIdentifier("intelligence.webSuggestions.saveKey.\(slot.rawValue)")
                MetalButton(PreferencesStrings.webSuggestionsRemoveKey) {
                    Task { await model.removeKey(for: slot) }
                }
                .disabled(!model.hasStoredKey(slot))
                .help(Text(PreferencesStrings.webSuggestionsRemoveKeyHelp))
                .accessibilityIdentifier("intelligence.webSuggestions.removeKey.\(slot.rawValue)")
            }
            SettingDetail(
                model.hasStoredKey(slot)
                    ? PreferencesStrings.webSuggestionsKeySaved
                    : PreferencesStrings.webSuggestionsKeyAbsent
            )
        }
    }

    private var name: LocalizedStringResource {
        PreferencesStrings.webSuggestionsKeyLabel(slot, provider: providerName)
    }

    /// Never seeded from the Keychain: a stored key stays where it is, and an empty
    /// field means "not entered this time" rather than "delete it".
    private var draft: Binding<String> {
        Binding(
            get: { model.draft(for: slot) },
            set: { model.setDraft($0, for: slot) }
        )
    }

    private func save() {
        Task { await model.saveKey(for: slot) }
    }
}
