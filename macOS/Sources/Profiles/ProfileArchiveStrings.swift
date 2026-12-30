// ProfileArchiveStrings — copy for the `.macampprofile` export/import entry.
//
// Split out of `ProfileStrings` (already 344 of the 400-line SwiftLint budget)
// rather than appended to it, following the repo's sibling-split remedy.
import Foundation

enum ProfileArchiveStrings {
    // MARK: - Preferences section

    // MARK: - Import opt-in

    static let importOptInTitle = LocalizedStringResource(
        "profiles.archive.importOptIn.title",
        defaultValue: "Also apply settings and equalizer presets?",
        comment: "Title of the dialog asking whether an import should apply global settings too"
    )

    static let importOptInMessage = LocalizedStringResource(
        "profiles.archive.importOptIn.message",
        defaultValue: """
        What was listened to always comes with a new listener. Settings and equalizer presets are shared by \
        everyone on this Mac, so taking them over changes yours. Your own presets are kept, and the added \
        ones get a new name.
        """,
        comment: "Body of the dialog warning that imported settings apply to the whole app"
    )

    static let importEverything = LocalizedStringResource(
        "profiles.archive.importOptIn.everything",
        defaultValue: "Import everything",
        comment: "Dialog button that imports the profile plus settings and equalizer presets"
    )

    static let importStatsOnly = LocalizedStringResource(
        "profiles.archive.importOptIn.statsOnly",
        defaultValue: "Import listening history only",
        comment: "Dialog button that imports the profile without touching global settings"
    )

    static let importCancel = LocalizedStringResource(
        "profiles.archive.importOptIn.cancel",
        defaultValue: "Cancel",
        comment: "Dialog button that abandons the profile import"
    )

    /// Appended to an imported equalizer preset whose name is already taken, so an
    /// existing preset is never overwritten.
    static let importedPresetSuffix = LocalizedStringResource(
        "profiles.archive.importedPresetSuffix",
        defaultValue: "(imported)",
        comment: "Suffix added to an imported equalizer preset whose name already exists"
    )

    // MARK: - Outcomes

    static let exportSucceeded = LocalizedStringResource(
        "profiles.archive.exportSucceeded",
        defaultValue: "Listener saved to a file",
        comment: "Toast shown after a profile file is written successfully"
    )

    static let exportFailed = LocalizedStringResource(
        "profiles.archive.exportFailed",
        defaultValue: "This listener couldn’t be saved to a file",
        comment: "Toast shown when writing a profile file fails"
    )

    static let importSucceeded = LocalizedStringResource(
        "profiles.archive.importSucceeded",
        defaultValue: "Listener added",
        comment: "Toast shown after a profile file is imported successfully"
    )

    static func importSucceededWithDrops(count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "profiles.archive.importSucceededWithDrops",
            defaultValue: """
            Listener added. Songs that aren’t in this library: \(count). Their play counts were skipped.
            """,
            comment: "Toast shown after an import that could not match every track to the local library"
        )
    }

    static let importFailed = LocalizedStringResource(
        "profiles.archive.importFailed",
        defaultValue: "There is no listener in this file",
        comment: "Toast shown when a profile file is missing, corrupt, or from a newer version"
    )
}
