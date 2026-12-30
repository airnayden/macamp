// IntelligenceLibraryBrowsingConsentSheet — the last screen before a provider may
// read the library.
//
// Shaped deliberately like ``IntelligenceConsentSheet``: same header/payload/notes/
// actions spine, same identifier scheme, same "it discloses, it does not decide"
// split. A listener who saw the connect-time sheet recognises this one, and the two
// are read side by side when the second is the one that mattered.
//
// IT DISCLOSES; IT DOES NOT DECIDE. Accepting calls back into the pane, which records
// consent and starts the turn; ``AppEnvironment/makeChatEngine`` re-checks the record
// for itself at the single commit point, so a second entry point added later inherits
// the gate instead of bypassing it.
//
// Every number on screen is forwarded from ``ToolProfile`` and ``ToolLoopEngine``
// through ``LibraryBrowsingDisclosure``; the provider's name is a BRAND and arrives
// as an interpolation, never as a `Text(verbatim:)` fragment glued to a sentence.
import SwiftUI

/// Shown once per connector, before the first question of a conversation with it.
struct IntelligenceLibraryBrowsingConsentSheet: View {
    let disclosure: LibraryBrowsingDisclosure
    /// Runs on acceptance: records consent and starts the turn.
    let onAccept: @MainActor () -> Void
    /// Runs on refusal. Nothing is written, not even the consent record.
    let onDecline: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntelligenceConsentFrame(
            icon: "books.vertical",
            title: PreferencesStrings.browsingConsentTitle,
            lead: PreferencesStrings.browsingConsentLead(provider: disclosure.displayName),
            heading: PreferencesStrings.browsingConsentPayloadHeading,
            items: [
                ConsentItem(text: PreferencesStrings.browsingConsentNamesItem),
                ConsentItem(text: PreferencesStrings.browsingConsentFacetsItem),
                ConsentItem(text: PreferencesStrings.browsingConsentStatsItem),
                ConsentItem(text: PreferencesStrings.browsingConsentSizeItem(
                    rows: disclosure.rowsPerLookup, characters: disclosure.charactersPerLookup
                )),
                ConsentItem(text: PreferencesStrings.browsingConsentRoundsItem(lookups: disclosure.lookupsPerQuestion)),
            ],
            notes: [
                PreferencesStrings.browsingConsentExclusions,
                PreferencesStrings.browsingConsentDefault,
                PreferencesStrings.browsingConsentReversible,
            ],
            prefix: "intelligence.browsingConsent.\(disclosure.id)",
            decline: ConsentAnswer(
                title: PreferencesStrings.browsingConsentCancel, help: PreferencesStrings.browsingConsentCancelHelp
            ) {
                onDecline()
                dismiss()
            },
            accept: ConsentAnswer(
                title: PreferencesStrings.browsingConsentAccept, help: PreferencesStrings.browsingConsentAcceptHelp
            ) {
                onAccept()
                dismiss()
            }
        )
    }
}

#Preview {
    IntelligenceLibraryBrowsingConsentSheet(
        disclosure: LibraryBrowsingDisclosure(id: "ollama", displayName: "Ollama"),
        onAccept: {},
        onDecline: {}
    )
}
