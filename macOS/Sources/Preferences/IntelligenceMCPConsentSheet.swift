// IntelligenceMCPConsentSheet — the last screen before an outside server's tools
// reach the model.
//
// Shaped deliberately like ``IntelligenceLibraryBrowsingConsentSheet`` and
// ``IntelligenceExternalAccessConsentSheet``: same header/payload/notes/actions
// spine, same identifier scheme, same "it discloses, it does not decide" split. A
// listener who saw one of those recognises this one.
//
// IT DISCLOSES; IT DOES NOT DECIDE. Accepting calls back into
// ``MCPServersSectionModel/acceptConsent()``, which records consent through
// `MCPServerConfigStore` — the only writer of that record — and only then flips the
// switch. Declining writes nothing at all, which is the half a test can check and a
// screenshot cannot.
//
// The three risk items are ``IntelligenceMCPConsentStrings``' subject; the fourth,
// naming the actual command, appears only for a command server, because a category
// warning a listener cannot connect to the row they are looking at is a warning they
// will learn to click past.
import AIConnectorMCP
import SwiftUI

/// Shown once per server, before its first switch-on.
struct IntelligenceMCPConsentSheet: View {
    let disclosure: MCPServerConsentDisclosure
    /// Runs on acceptance. Records consent, then enables the server.
    let onAccept: @MainActor () -> Void
    /// Runs on refusal. Nothing is written; the switch stays off.
    let onDecline: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntelligenceConsentFrame(
            icon: "exclamationmark.shield",
            title: PreferencesStrings.mcpConsentTitle,
            lead: PreferencesStrings.mcpConsentLead(server: disclosure.serverName),
            heading: PreferencesStrings.mcpConsentHeading,
            items: risks,
            notes: [PreferencesStrings.mcpConsentReviewNote, PreferencesStrings.mcpConsentReversibleNote],
            prefix: "intelligence.mcp.consent.\(disclosure.id.uuidString)",
            decline: ConsentAnswer(
                title: PreferencesStrings.mcpConsentCancel, help: PreferencesStrings.mcpConsentCancelHelp
            ) {
                onDecline()
                dismiss()
            },
            accept: ConsentAnswer(
                title: PreferencesStrings.mcpConsentAccept, help: PreferencesStrings.mcpConsentAcceptHelp
            ) {
                onAccept()
                dismiss()
            }
        )
    }

    /// Three that are true of every server from outside, then, for a command server only, the
    /// program this one would start.
    private var risks: [ConsentItem] {
        var risks = [
            ConsentItem(text: PreferencesStrings.mcpConsentInjectionItem, kind: .risk, element: "injection"),
            ConsentItem(text: PreferencesStrings.mcpConsentPlaybackItem, kind: .risk, element: "playback"),
            ConsentItem(text: PreferencesStrings.mcpConsentProcessItem, kind: .risk, element: "process"),
        ]
        if let command = disclosure.command {
            risks.append(ConsentItem(
                text: PreferencesStrings.mcpConsentCommandItem(command: command), kind: .risk, element: "command"
            ))
        }
        return risks
    }
}

#Preview {
    IntelligenceMCPConsentSheet(
        disclosure: MCPServerConsentDisclosure(
            id: UUID(),
            serverName: "Example Tools",
            command: "npx"
        ),
        onAccept: {},
        onDecline: {}
    )
}
