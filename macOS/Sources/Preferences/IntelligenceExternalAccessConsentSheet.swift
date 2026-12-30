// IntelligenceExternalAccessConsentSheet — the last screen before the port opens.
//
// Shaped deliberately like the two disclosures before it — same header / payload /
// notes / actions spine, same identifier scheme, same "it discloses, it does not
// decide" split — so a listener who saw either of those recognises this one.
//
// IT DISCLOSES; IT DOES NOT DECIDE. Accepting calls back into the section, which
// records consent and turns the switch on; ``MCPExternalAccessModel/apply(settings:)``
// re-checks the record for itself before it binds anything, so a second entry point
// added later inherits the gate instead of bypassing it.
//
// The two numbers on screen come from ``ToolProfile/external`` and the listener's own
// port setting, forwarded through ``ExternalAccessDisclosure``. Nothing is restated.
import DesignSystem
import SwiftUI

/// Shown once, before other apps on this Mac may first ask about the library.
struct IntelligenceExternalAccessConsentSheet: View {
    let disclosure: ExternalAccessDisclosure
    /// Runs on acceptance: records consent and switches external access on.
    let onAccept: @MainActor () -> Void
    /// Runs on refusal. Nothing is written and the switch stays off.
    let onDecline: @MainActor () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntelligenceConsentFrame(
            icon: "network.badge.shield.half.filled",
            title: PreferencesStrings.externalAccessConsentTitle,
            lead: PreferencesStrings.externalAccessConsentLead,
            heading: PreferencesStrings.externalAccessConsentPayloadHeading,
            items: [
                ConsentItem(text: PreferencesStrings.externalAccessConsentNamesItem),
                ConsentItem(text: PreferencesStrings.externalAccessConsentFacetsItem),
                ConsentItem(text: PreferencesStrings.externalAccessConsentStatsItem),
                ConsentItem(text: PreferencesStrings.externalAccessConsentSizeItem(
                    rows: disclosure.rowsPerLookup, characters: disclosure.charactersPerLookup
                )),
                ConsentItem(text: PreferencesStrings.externalAccessConsentProposalsItem),
            ],
            notes: [
                PreferencesStrings.externalAccessConsentExclusions,
                PreferencesStrings.externalAccessConsentLoopback(port: disclosure.port),
                PreferencesStrings.externalAccessConsentIdentity,
                PreferencesStrings.externalAccessConsentReversible,
            ],
            prefix: "intelligence.externalAccess.consent",
            decline: ConsentAnswer(
                title: PreferencesStrings.externalAccessConsentCancel,
                help: PreferencesStrings.externalAccessConsentCancelHelp
            ) {
                onDecline()
                dismiss()
            },
            accept: ConsentAnswer(
                title: PreferencesStrings.externalAccessConsentAccept,
                help: PreferencesStrings.externalAccessConsentAcceptHelp
            ) {
                onAccept()
                dismiss()
            }
        ) { controlGrant }
    }

    /// The control grant gets its OWN block, not another line of the list.
    ///
    /// Every line above it describes something a tool may READ. Taking the transport is a
    /// different kind of thing — audible, immediate, and attributable to nobody, since MacAMP
    /// cannot tell which program is connected — so folding it into the same list would let a
    /// listener accept it by reading past it.
    private var controlGrant: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "play.slash")
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .accessibilityHidden(true)
                Text(PreferencesStrings.externalAccessConsentControlHeading)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(size: 13.5, weight: .semibold))
            SettingDetail(PreferencesStrings.externalAccessConsentControlItem)
            SettingDetail(PreferencesStrings.externalAccessConsentControlOptIn)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard(cornerRadius: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("intelligence.externalAccess.consent.control")
    }
}
