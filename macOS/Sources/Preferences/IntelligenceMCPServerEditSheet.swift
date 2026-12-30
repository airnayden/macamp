// IntelligenceMCPServerEditSheet — where a server is described, and nowhere else.
//
// ── THE FIELDS BIND TO A DRAFT, NEVER TO THE STORE ───────────────────────────
//
// Same rule ``IntelligenceConnectorConfigSheet`` follows: `$draft.…` is a value
// nothing observes, so a keystroke costs a redraw of this sheet and not a write to
// `UserDefaults` plus a Keychain round trip. Save is the only path out of here, and
// Cancel simply drops the draft.
//
// ── NAMES AND VALUES ARE ENTERED IN DIFFERENT FIELDS ON PURPOSE ──────────────
//
// ``MCPServerDescriptor`` persists credential NAMES; the VALUES go to the Keychain
// through `MCPServerConfigStore.save(_:secretValues:)`, which settles both stores
// together. The layout mirrors that split — a plain field for the names, secure
// fields underneath for their values — because a single "Authorization: Bearer …"
// field is one paste away from putting a token in the plist that
// `MCPServerConfigPersistenceTests` proves must never hold one.
//
// ── SAVING DOES NOT ENABLE ───────────────────────────────────────────────────
//
// A saved server is off and unconsented. Nothing here can grant either; that is
// ``IntelligenceMCPConsentSheet``'s job, reached from the row's switch.
import AIConnectorMCP
import DesignSystem
import SwiftUI

/// The sheet that describes one MCP server, committing on Save and on nothing else.
struct IntelligenceMCPServerEditSheet: View {
    let request: MCPServerEditRequest
    /// Runs on Save with the described server and any credential values typed.
    let onCommit: @MainActor (MCPServerDescriptor, [String: String]) async -> Void

    @State private var draft: MCPServerDraft
    @State private var isCommitting = false

    @Environment(\.dismiss) private var dismiss

    @MainActor
    init(
        request: MCPServerEditRequest,
        onCommit: @escaping @MainActor (MCPServerDescriptor, [String: String]) async -> Void
    ) {
        self.request = request
        self.onCommit = onCommit
        _draft = State(initialValue: MCPServerDraft(existing: request.existing))
    }

    var body: some View {
        MetalSheet(
            title: request.existing == nil ? PreferencesStrings.mcpEditAddTitle : PreferencesStrings.mcpEditChangeTitle,
            message: PreferencesStrings.mcpEditSubtitle,
            width: 480,
            identifier: identifier("sheet")
        ) {
            VStack(alignment: .leading, spacing: 14) {
                NamedField(name: PreferencesStrings.mcpFieldName) {
                    GlassField(
                        name: Text(PreferencesStrings.mcpFieldName),
                        text: $draft.name,
                        prompt: Text(PreferencesStrings.mcpFieldNamePrompt),
                        isFirst: true,
                        identifier: identifier("nameField")
                    )
                }
                HiFiSegments(PreferencesStrings.mcpFieldTransport, selection: $draft.transport, choices: [
                    .init(.stdio, PreferencesStrings.mcpTransportStdio, identifier: identifier("transport.stdio")),
                    .init(.http, PreferencesStrings.mcpTransportHTTP, identifier: identifier("transport.http")),
                ])
                switch draft.transport {
                case .stdio: commandFields
                case .http: addressFields
                }
                if !draft.secretNames.isEmpty { secretFields }
            }
        } keys: {
            MetalButton(PreferencesStrings.mcpEditCancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier(identifier("cancelButton"))
            MetalButton(PreferencesStrings.mcpEditSave, isMain: true, action: commit)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.descriptor(id: request.id, existing: request.existing) == nil)
                .help(Text(PreferencesStrings.mcpEditSaveHelp))
                .accessibilityIdentifier(identifier("saveButton"))
        }
        .disabled(isCommitting)
    }

    private func identifier(_ element: String) -> String {
        "intelligence.mcp.edit.\(element)"
    }

    private func commit() {
        guard !isCommitting,
              let descriptor = draft.descriptor(id: request.id, existing: request.existing)
        else { return }
        isCommitting = true
        Task {
            await onCommit(descriptor, draft.enteredSecretValues)
            isCommitting = false
            dismiss()
        }
    }
}

// MARK: - Fields

private extension IntelligenceMCPServerEditSheet {
    @ViewBuilder
    var commandFields: some View {
        field(
            PreferencesStrings.mcpFieldCommand,
            text: $draft.command,
            prompt: Text(verbatim: "npx"),
            caption: PreferencesStrings.mcpFieldCommandCaption,
            element: "commandField"
        )
        field(
            PreferencesStrings.mcpFieldArguments,
            text: $draft.argumentsText,
            lines: 2,
            caption: PreferencesStrings.mcpFieldArgumentsCaption,
            element: "argumentsField"
        )
        field(
            PreferencesStrings.mcpFieldEnvironmentKeys,
            text: $draft.environmentKeysText,
            lines: 2,
            caption: PreferencesStrings.mcpFieldEnvironmentKeysCaption,
            element: "environmentKeysField"
        )
    }

    @ViewBuilder
    var addressFields: some View {
        field(
            PreferencesStrings.mcpFieldURL,
            text: $draft.address,
            prompt: Text(verbatim: "https://example.com/mcp"),
            caption: PreferencesStrings.mcpFieldURLCaption,
            element: "addressField"
        )
        if !draft.address.isEmpty, draft.parsedAddress == nil {
            SettingNotice(kind: .warning, text: Text(PreferencesStrings.mcpFieldURLInvalid))
                .accessibilityIdentifier(identifier("addressInvalid"))
        }
        field(
            PreferencesStrings.mcpFieldHeaderKeys,
            text: $draft.headerKeysText,
            lines: 2,
            caption: PreferencesStrings.mcpFieldHeaderKeysCaption,
            element: "headerKeysField"
        )
    }

    func field(
        _ name: LocalizedStringResource,
        text: Binding<String>,
        prompt: Text? = nil,
        lines: Int = 1,
        caption: LocalizedStringResource,
        element: String
    ) -> some View {
        NamedField(name: name) {
            GlassField(name: Text(name), text: text, prompt: prompt, lines: lines, identifier: identifier(element))
            SettingDetail(caption)
        }
    }

    /// One hidden field per declared name. Blank means "leave what is saved alone",
    /// which is why an empty value is dropped rather than written through.
    var secretFields: some View {
        NamedField(name: PreferencesStrings.mcpFieldSecretsHeading) {
            ForEach(draft.secretNames, id: \.self) { name in
                GlassField(
                    name: Text(verbatim: name),
                    text: secretBinding(for: name),
                    prompt: Text(verbatim: name),
                    isSecret: true,
                    identifier: identifier("secretField.\(name)")
                )
            }
            SettingDetail(PreferencesStrings.mcpFieldSecretsCaption)
        }
    }

    func secretBinding(for name: String) -> Binding<String> {
        Binding(
            get: { draft.secretValues[name] ?? "" },
            set: { draft.secretValues[name] = $0 }
        )
    }
}

#Preview {
    IntelligenceMCPServerEditSheet(request: MCPServerEditRequest(id: UUID(), existing: nil)) { _, _ in }
        .designTokens(.standard)
}
