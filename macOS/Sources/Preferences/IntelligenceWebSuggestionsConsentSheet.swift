// IntelligenceWebSuggestionsConsentSheet — the last screen before a song title
// leaves this Mac.
//
// Shaped deliberately like ``IntelligenceMCPConsentSheet`` and
// ``IntelligenceExternalAccessConsentSheet``: same header / payload / notes /
// actions spine, same identifier scheme, same "it discloses, it does not decide"
// split. A listener who saw either of those recognises this one.
//
// IT DISCLOSES; IT DOES NOT DECIDE. Accepting calls back into
// ``WebSuggestionsSectionModel/acceptConsent()``, which is the only writer of
// `AppSettings.webSuggestionsConsented`; declining writes nothing at all, which is
// the half a test can check and a screenshot cannot.
//
// The two provider names arrive as DATA on ``WebSuggestionsDisclosure`` and are
// interpolated into localized templates, never spelled into English copy — the same
// treatment an MCP server's own name gets.
import SwiftUI

/// Shown once, before looking up music on the web is first switched on.
struct IntelligenceWebSuggestionsConsentSheet: View {
    let disclosure: WebSuggestionsDisclosure
    /// Runs on acceptance. Records the disclosure, then enables the feature.
    let onAccept: @MainActor () -> Void
    /// Runs on refusal. Nothing is written; the switch stays off.
    let onDecline: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntelligenceConsentFrame(
            icon: "globe",
            title: PreferencesStrings.webSuggestionsConsentTitle,
            lead: PreferencesStrings.webSuggestionsConsentLead,
            heading: PreferencesStrings.webSuggestionsConsentHeading,
            items: [
                ConsentItem(
                    text: PreferencesStrings.webSuggestionsConsentSearchItem(provider: disclosure.searchProviderName),
                    element: "search"
                ),
                ConsentItem(
                    text: PreferencesStrings.webSuggestionsConsentVideoItem(provider: disclosure.videoProviderName),
                    element: "video"
                ),
                ConsentItem(text: PreferencesStrings.webSuggestionsConsentCloudOnlyItem, element: "cloudOnly"),
                ConsentItem(text: PreferencesStrings.webSuggestionsConsentRateLimitItem, element: "rateLimit"),
            ],
            notes: [
                PreferencesStrings.webSuggestionsConsentExclusions,
                PreferencesStrings.webSuggestionsConsentReversible,
            ],
            prefix: "intelligence.webSuggestions.consent",
            decline: ConsentAnswer(
                title: PreferencesStrings.webSuggestionsConsentCancel,
                help: PreferencesStrings.webSuggestionsConsentCancelHelp
            ) {
                onDecline()
                dismiss()
            },
            accept: ConsentAnswer(
                title: PreferencesStrings.webSuggestionsConsentAccept,
                help: PreferencesStrings.webSuggestionsConsentAcceptHelp
            ) {
                onAccept()
                dismiss()
            }
        )
    }
}

#Preview {
    IntelligenceWebSuggestionsConsentSheet(
        disclosure: .live,
        onAccept: {},
        onDecline: {}
    )
}
