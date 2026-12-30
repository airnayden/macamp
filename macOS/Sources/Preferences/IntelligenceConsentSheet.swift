// IntelligenceConsentSheet — the last screen before anything leaves this Mac.
//
// ── WHY IT IS NESTED INSIDE THE SETUP SHEET ────────────────────────────────────
//
// This is presented FROM ``IntelligenceConnectorConfigSheet``, not from the
// provider section. The two sheets are one decision: declining here must leave the
// setup sheet standing with the draft intact, so the listener can change the
// address or simply Cancel. Presenting it as a sibling of the setup sheet would
// race the outer dismiss and drop the draft on a decline.
//
// ── IT DISCLOSES; IT DOES NOT DECIDE ───────────────────────────────────────────
//
// Accepting calls back into ``IntelligenceConnectorConfigModel``, whose ``save()``
// re-checks consent for itself. So the refusal is enforced at the single commit
// point rather than by this view remembering to ask — a second Save path added
// later inherits the gate instead of bypassing it.
//
// Every number on screen is forwarded from ``ConnectorPayloadBudget`` through
// ``IntelligenceConsentDisclosure``; the provider's name is a BRAND and arrives as
// an interpolation, never as a `Text(verbatim:)` fragment glued to a sentence.
import SwiftUI

/// Shown once per connector, before its first save.
struct IntelligenceConsentSheet: View {
    let disclosure: IntelligenceConsentDisclosure
    /// Runs on acceptance. The presenter records consent and commits; this view
    /// never writes to a store itself.
    let onAccept: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntelligenceConsentFrame(
            icon: "network",
            title: PreferencesStrings.connectorConsentTitle,
            lead: PreferencesStrings.connectorConsentLead(provider: disclosure.displayName),
            heading: PreferencesStrings.connectorConsentPayloadHeading,
            items: [
                ConsentItem(text: PreferencesStrings.connectorConsentRequestItem(
                    characters: disclosure.requestCharacters
                )),
                ConsentItem(text: PreferencesStrings.connectorConsentGenresItem(count: disclosure.genres)),
                ConsentItem(text: PreferencesStrings.connectorConsentArtistsItem(count: disclosure.artists)),
            ],
            notes: [
                PreferencesStrings.connectorConsentExclusions,
                PreferencesStrings.connectorConsentDefault,
                PreferencesStrings.connectorConsentReversible,
            ],
            prefix: "intelligence.connectorConsent.\(disclosure.id)",
            decline: ConsentAnswer(
                title: PreferencesStrings.connectorConsentCancel,
                help: PreferencesStrings.connectorConsentCancelHelp
            ) { dismiss() },
            accept: ConsentAnswer(
                title: PreferencesStrings.connectorConsentAccept,
                help: PreferencesStrings.connectorConsentAcceptHelp,
                action: onAccept
            )
        )
    }
}

#Preview {
    IntelligenceConsentSheet(
        disclosure: IntelligenceConsentDisclosure(id: "anthropic", displayName: "Anthropic Claude")
    ) {}
}
