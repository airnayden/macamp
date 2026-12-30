// IntelligenceMCPServersSetting — the list, the switches, and the two sheets.
//
// ── THE VIEW HOLDS NO POLICY ─────────────────────────────────────────────────
//
// Every decision — may this be enabled, does the disclosure appear, what does the
// status say — is ``MCPServersSectionModel``'s. This file positions and paints. The
// switch's binding setter is one call into the model, so the consent gate cannot be
// bypassed by adding a second control here later.
import AIConnectorMCP
import DesignSystem
import SwiftUI

struct IntelligenceMCPServersSetting: View {
    @State private var model: MCPServersSectionModel

    @MainActor
    init(settings: AppSettings) {
        _model = State(initialValue: .live(settings: settings))
    }

    var body: some View {
        SettingRow(.moreTools) {
            MetalButton(PreferencesStrings.mcpAdd) { model.beginAdd() }
                .help(Text(PreferencesStrings.mcpAddHelp))
                .accessibilityIdentifier("intelligence.mcp.addButton")
        } below: {
            ForEach(model.servers) { MCPServerRow(model: model, server: $0) }
            if !model.servers.isEmpty {
                SettingDetail(PreferencesStrings.mcpTimeoutCaption(seconds: Int(model.probeTimeoutSeconds)))
            }
            if model.didFailToPersist {
                SettingNotice(kind: .warning, text: Text(PreferencesStrings.mcpPersistFailed))
            }
        }
        .sheet(item: $model.editing) { request in
            IntelligenceMCPServerEditSheet(request: request) { descriptor, secretValues in
                await model.save(descriptor, secretValues: secretValues)
            }
        }
        .sheet(item: $model.consenting) { disclosure in
            IntelligenceMCPConsentSheet(
                disclosure: disclosure,
                onAccept: { model.acceptConsent() },
                onDecline: { model.declineConsent() }
            )
        }
    }
}

/// One server: what it is, whether it may be used, and whether it answers.
private struct MCPServerRow: View {
    let model: MCPServersSectionModel
    let server: MCPServerDescriptor

    @State private var isTesting = false

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                identity
                Spacer(minLength: 0)
                Toggle(isOn: isOn) { Text(PreferencesStrings.mcpEnableHelp) }
                    .toggleStyle(HiFiSwitchStyle())
                    .help(Text(PreferencesStrings.mcpEnableHelp))
                    .pointingHandCursor()
                    .accessibilityIdentifier("intelligence.mcp.enableToggle.\(server.id.uuidString)")
            }
            BesideOrBelow {
                statusLine
                keys
            }
        }
        .padding(12)
        .hiFiCard(cornerRadius: 8)
    }

    /// The NAME and the endpoint are things the listener typed — data, rendered
    /// verbatim. The transport kind is the app's own word for a category, so it is
    /// catalog copy.
    private var identity: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: server.name)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            HStack(spacing: 5) {
                Text(server.endpoint.command == nil
                    ? PreferencesStrings.mcpTransportHTTP
                    : PreferencesStrings.mcpTransportStdio)
                Text(verbatim: server.endpoint.command ?? server.endpoint.address?.absoluteString ?? "")
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .truncationMode(.middle)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        }
        .lineLimit(1)
    }

    /// Switching ON is routed through the model so an unconsented server raises the
    /// disclosure and NOTHING is written. Switching OFF is immediate.
    private var isOn: Binding<Bool> {
        Binding(
            get: { server.isEnabled },
            set: { model.setEnabled($0, forServerID: server.id) }
        )
    }
}

private extension MCPServerRow {
    var status: MCPServerConnectionStatus {
        model.status(for: server.id)
    }

    var statusLine: some View {
        VStack(alignment: .leading, spacing: 3) {
            ConnectorStatusLine(
                text: statusMessage, state: lineState, identifier: "intelligence.mcp.statusText"
            )
            if case let .unreachable(diagnostic) = status {
                SettingDetail(Text(verbatim: diagnostic))
                    .accessibilityIdentifier("intelligence.mcp.failureReason.\(server.id.uuidString)")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("intelligence.mcp.status.\(server.id.uuidString)")
    }

    var statusMessage: LocalizedStringResource {
        switch status {
        case .disabled: PreferencesStrings.mcpStatusDisabled
        case .untested: PreferencesStrings.mcpStatusUntested
        case .testing: PreferencesStrings.mcpStatusTesting
        case let .connected(toolCount): PreferencesStrings.mcpStatusConnected(tools: toolCount)
        case .unreachable: PreferencesStrings.mcpStatusUnreachable
        }
    }

    var lineState: ConnectorStatusLine.State {
        switch status {
        case .connected: .ready
        case .unreachable: .failed
        case .testing: .checking
        case .disabled, .untested: .unknown
        }
    }

    var keys: some View {
        HStack(spacing: 8) {
            MetalButton(PreferencesStrings.mcpTest) {
                isTesting = true
                Task {
                    await model.test(serverID: server.id)
                    isTesting = false
                }
            }
            .disabled(isTesting)
            .help(Text(PreferencesStrings.mcpTestHelp))
            .accessibilityIdentifier("intelligence.mcp.testButton.\(server.id.uuidString)")
            MetalButton(PreferencesStrings.mcpEdit) { model.beginEdit(server) }
                .help(Text(PreferencesStrings.mcpEditHelp))
                .accessibilityIdentifier("intelligence.mcp.editButton.\(server.id.uuidString)")
            MetalButton(PreferencesStrings.mcpRemove) { Task { await model.remove(serverID: server.id) } }
                .help(Text(PreferencesStrings.mcpRemoveHelp))
                .accessibilityIdentifier("intelligence.mcp.removeButton.\(server.id.uuidString)")
        }
    }
}
