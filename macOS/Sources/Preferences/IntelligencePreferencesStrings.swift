// IntelligencePreferencesStrings — user-facing copy for the Intelligence pane.
//
// Split out of `PreferencesStrings` (which is close to the 400-line file ceiling)
// exactly as `KaraokePreferencesStrings` was, and declared as an extension so call
// sites keep reading `PreferencesStrings.<name>`. Same conventions as the parent:
// every label is a `LocalizedStringResource` with an English `defaultValue` and a
// dotted `app.preferences.intelligence.*` key, which is the single handoff list
// for translation.
//
// NOT declared here: the availability REASON messages. Those already exist as
// `AssistantAvailabilityStrings` in PlayerCore and are reached through
// `AssistantUnavailableReason.message`, so the pane renders the same sentence the
// rest of the app does rather than a second, drifting copy.
//
// "Apple Intelligence" is Apple's product name and stays as written in the English
// copy; the "MacAMP" brand never appears here, so no verbatim brand token is
// needed.
import Foundation
import Services

extension PreferencesStrings {
    // MARK: Availability status

    static let intelligenceStatusAvailable = LocalizedStringResource(
        "app.preferences.intelligence.status.available",
        defaultValue: "Ready on this device.",
        comment: "Status shown when the on-device language model is reachable and enabled"
    )
    static let intelligenceStatusFallback = LocalizedStringResource(
        "app.preferences.intelligence.status.fallback",
        defaultValue: "Requests still work — they are matched without the language model.",
        comment: "Explains that the heuristic tier keeps working when the on-device model is unavailable"
    )

    // MARK: Feature bundles

    static let intelligenceNLCreation = LocalizedStringResource(
        "app.preferences.intelligence.nlCreation",
        defaultValue: "Playlists from a description",
        comment: "Switch label: create playlists by describing them in plain language"
    )

    // MARK: Audio analysis

    static let intelligenceAnalysisCaption = LocalizedStringResource(
        "app.preferences.intelligence.analysis.caption",
        defaultValue: "Measures tempo, energy and brightness so mixes and rules can use them. Runs only when you start it.",
        comment: "Explains what the audio-analysis pass does and that it never starts on its own"
    )
    static let intelligenceAnalysisStartHelp = LocalizedStringResource(
        "app.preferences.intelligence.analysis.startHelp",
        defaultValue: "Analyze only the songs that have no up-to-date measurements yet",
        comment: "Tooltip on the incremental Analyze Library button"
    )
    static let intelligenceAnalysisRescanHelp = LocalizedStringResource(
        "app.preferences.intelligence.analysis.rescanHelp",
        defaultValue: "Measure every song again, in case something was missed",
        comment: "Tooltip on the Re-analyze Library button"
    )
    static let intelligenceAnalysisRescanConfirmTitle = LocalizedStringResource(
        "app.preferences.intelligence.analysis.rescanConfirmTitle",
        defaultValue: "Re-analyze your whole library?",
        comment: "Title of the confirmation asked before a full re-analysis"
    )
    static let intelligenceAnalysisRescanConfirmMessage = LocalizedStringResource(
        "app.preferences.intelligence.analysis.rescanConfirmMessage",
        defaultValue: """
        This discards every measurement MacAMP has cached and decodes every audio file again. \
        On a large library it can take a long time. You can pause or stop it at any point, \
        and your music files are never changed.
        """,
        comment: "Honest description of what a full re-analysis costs, shown in the confirmation"
    )
    static let intelligenceAnalysisRescanConfirmAction = LocalizedStringResource(
        "app.preferences.intelligence.analysis.rescanConfirmAction",
        defaultValue: "Re-analyze",
        comment: "Destructive confirm button of the full re-analysis dialog"
    )
    static let intelligenceAnalysisRescanCancel = LocalizedStringResource(
        "app.preferences.intelligence.analysis.rescanCancel",
        defaultValue: "Cancel",
        comment: "Cancel button of the full re-analysis dialog"
    )
    static let intelligenceAnalysisRunning = LocalizedStringResource(
        "app.preferences.intelligence.analysis.running",
        defaultValue: "Analyzing…",
        comment: "Status shown while the audio-analysis pass is running"
    )
    static let intelligenceAnalysisEmpty = LocalizedStringResource(
        "app.preferences.intelligence.analysis.empty",
        defaultValue: "Nothing to analyze yet — add music to your library first.",
        comment: "Coverage line shown when the library holds no analyzable tracks"
    )

    /// "3 tracks could not be analyzed" — the honest footnote behind a figure that
    /// never reaches 100%.
    static func intelligenceAnalysisSkipped(count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.preferences.intelligence.analysis.skipped",
            defaultValue: "\(count.formatted()) songs could not be analyzed and are skipped.",
            comment: "Footnote explaining why the analyzed percentage stays below 100%"
        )
    }
}
