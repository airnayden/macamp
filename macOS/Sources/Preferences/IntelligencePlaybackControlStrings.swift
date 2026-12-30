// IntelligencePlaybackControlStrings — letting other programs control playback, in words.
//
// A SEVENTH `PreferencesStrings` extension file, for the reason there are already
// six: `swiftlint --strict` caps a file at 400 lines and extension members do not
// count against the parent declaration, so every call site still reads
// `PreferencesStrings.<name>`.
//
// The switch for other programs is OFF, unlike the assistant's own, so its caption opens by
// saying so.
import Foundation

extension PreferencesStrings {
    // MARK: External programs

    static let externalAccessControlToggle = LocalizedStringResource(
        "app.preferences.intelligence.external.control.toggle",
        defaultValue: "Also let them play and pause your music",
        comment: "The switch allowing a connected external program to control playback"
    )

    static let externalAccessControlCaption = LocalizedStringResource(
        "app.preferences.intelligence.external.control.caption",
        defaultValue:
        "Off by default. A connected tool could start, pause and skip your music, and change what plays next.",
        comment: "Caption under the external playback-control switch, stating the default and what it allows"
    )

    static let externalAccessControlNeedsAccess = LocalizedStringResource(
        "app.preferences.intelligence.external.control.needsAccess",
        defaultValue: "Allow external access first.",
        comment: "Caption explaining that the external playback-control switch depends on external access being on"
    )

    // MARK: The disclosure's own line

    static let externalAccessConsentControlHeading = LocalizedStringResource(
        "app.preferences.intelligence.external.consent.control.heading",
        defaultValue: "Controlling your music is a separate switch:",
        comment: "Heading of the disclosure block that separates reading the library from controlling playback"
    )

    static let externalAccessConsentControlItem = LocalizedStringResource(
        "app.preferences.intelligence.external.consent.control.item",
        defaultValue:
        "Accepting this lets tools READ your library. It does not let them touch the player.",
        comment: "Disclosure line stating that accepting external access does not grant playback control"
    )

    static let externalAccessConsentControlOptIn = LocalizedStringResource(
        "app.preferences.intelligence.external.consent.control.optIn",
        defaultValue:
        "Starting, pausing and skipping your music needs the second switch beside this one, which stays off until you turn it on.",
        comment: "Disclosure line naming the separate opt-in required before an external program may control playback"
    )
}
