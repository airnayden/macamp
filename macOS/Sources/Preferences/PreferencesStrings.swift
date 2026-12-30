// PreferencesStrings — user-facing copy for the Settings window.
//
// Every label resolves through a `LocalizedStringResource` with an English
// `defaultValue`, so the running app and previews show real copy now and the
// dotted keys (`app.preferences.<area>.<element>`) are the single handoff list
// for Task 44. Copy deliberately avoids the "MacAMP" brand (the brand is never
// localized; it is rendered with `Text(verbatim: "MacAMP")` at call sites).
//
// Strings already owned elsewhere are reused at the call sites rather than
// duplicated here: ReplayGain copy from `MacAMPStrings.player*`, visual-mode
// names from `VisualizerStrings.modeName`, and the music-folders pane from
// `FileAccessStrings` (Task 29).
import Foundation

/// Localized copy for the Preferences window and its panes.
enum PreferencesStrings {
    // MARK: Tab titles

    static let tabGeneral = LocalizedStringResource(
        "app.preferences.tab.general",
        defaultValue: "General",
        comment: "Preferences tab: general appearance and startup options"
    )
    static let tabLibrary = LocalizedStringResource(
        "app.preferences.tab.library",
        defaultValue: "Library",
        comment: "Preferences tab: music folders and library options"
    )
    static let tabPlayback = LocalizedStringResource(
        "app.preferences.tab.playback",
        defaultValue: "Playback",
        comment: "Preferences tab: playback and normalization options"
    )
    static let tabUpdates = LocalizedStringResource(
        "app.preferences.tab.updates",
        defaultValue: "Updates",
        comment: "Preferences tab: software-update channel"
    )
    static let tabAcknowledgments = LocalizedStringResource(
        "app.preferences.tab.acknowledgments",
        defaultValue: "Acknowledgments",
        comment: "Preferences tab: open-source acknowledgments"
    )

    // MARK: General pane

    static let appearance = LocalizedStringResource(
        "app.preferences.general.appearance",
        defaultValue: "Appearance",
        comment: "Label for the Light/Dark/System appearance picker"
    )

    // MARK: Playback pane

    static let replayGainOff = LocalizedStringResource(
        "app.preferences.playback.replayGain.off",
        defaultValue: "Off",
        comment: "ReplayGain option: no loudness normalization"
    )

    // MARK: Online pane

    static let onlineData = LocalizedStringResource(
        "app.preferences.online.data",
        defaultValue: "Online song, artist & album info",
        comment: "Toggle that enables fetching song, artist and album info from the internet"
    )
    static let onlineDataCaption = LocalizedStringResource(
        "app.preferences.online.data.caption",
        defaultValue: "Fetch descriptions, biographies and album details from the internet (MusicBrainz, Wikipedia).",
        comment: "Explains the online song/artist/album info toggle"
    )
    static let onlineLyrics = LocalizedStringResource(
        "app.preferences.online.lyrics",
        defaultValue: "Online lyrics",
        comment: "Toggle that enables fetching lyrics from the internet"
    )
    static let onlineLyricsCaption = LocalizedStringResource(
        "app.preferences.online.lyrics.caption",
        defaultValue: "Fetch lyrics from the internet (LRCLIB) when a song has none embedded.",
        comment: "Explains the online lyrics toggle"
    )
    static let onlineCovers = LocalizedStringResource(
        "app.preferences.online.covers",
        defaultValue: "Online album covers",
        comment: "Toggle that enables fetching missing album covers from the internet"
    )
    static let onlineCoversCaption = LocalizedStringResource(
        "app.preferences.online.covers.caption",
        defaultValue: "Fetch missing album covers from the internet (iTunes). Sends the artist and album name.",
        comment: "Explains the online album covers toggle, including what it sends to iTunes"
    )
    static let onlineDataDisabledHint = LocalizedStringResource(
        "app.preferences.online.data.disabledHint",
        defaultValue: """
        Looking things up online is off. Turn it on in Settings ▸ Library to see more about songs, artists \
        and albums.
        """,
        comment: "Shown in the Info panel when online info is disabled"
    )
    static let onlineLyricsDisabledHint = LocalizedStringResource(
        "app.preferences.online.lyrics.disabledHint",
        defaultValue: "Looking up lyrics online is off. Turn it on in Settings ▸ Library.",
        comment: "Shown in the Lyrics panel when online lyrics are disabled"
    )

    // MARK: Updates pane

    static let updateChannel = LocalizedStringResource(
        "app.preferences.updates.channel",
        defaultValue: "Update channel",
        comment: "Label for the software-update channel picker"
    )
    static let updateChannelStable = LocalizedStringResource(
        "app.preferences.updates.channel.stable",
        defaultValue: "Stable",
        comment: "Update channel option: shipping releases only"
    )
    static let updateChannelBeta = LocalizedStringResource(
        "app.preferences.updates.channel.beta",
        defaultValue: "Beta",
        comment: "Update channel option: pre-release builds"
    )
    static let checkForUpdates = LocalizedStringResource(
        "app.preferences.updates.check",
        defaultValue: "Check for Updates…",
        comment: "Button that checks for software updates"
    )
    static let checkForUpdatesHelp = LocalizedStringResource(
        "app.preferences.updates.check.help",
        defaultValue: "Look for a new version of MacAMP now.",
        comment: "Tooltip on the button that checks for software updates"
    )
    static let updatesAutomatic = LocalizedStringResource(
        "app.preferences.updates.automatic",
        defaultValue: "MacAMP also checks for updates automatically in the background.",
        comment: "Caption explaining that update checks also happen on their own"
    )
}

// MARK: - Interface language

extension PreferencesStrings {
    static let language = LocalizedStringResource(
        "app.preferences.general.language",
        defaultValue: "Language",
        comment: "Label for the picker choosing the language the interface is shown in"
    )
    static let languageSystem = LocalizedStringResource(
        "app.preferences.general.language.system",
        defaultValue: "System (automatic)",
        comment: "Language option: follow the language chosen in macOS System Settings"
    )
    static let languageCaption = LocalizedStringResource(
        "app.preferences.general.language.caption",
        defaultValue: "The new language appears the next time MacAMP starts.",
        comment: "Caption stating that a language change only takes effect after a restart"
    )
    static let languageRelaunch = LocalizedStringResource(
        "app.preferences.general.language.relaunch",
        defaultValue: "Relaunch now",
        comment: "Button that quits MacAMP and opens it again so the new language takes effect"
    )
    static let languageRelaunchHelp = LocalizedStringResource(
        "app.preferences.general.language.relaunch.help",
        defaultValue: "Quit MacAMP and open it again to switch language now.",
        comment: "Tooltip on the button that relaunches the app to apply the chosen language"
    )
    static let languageRelaunchFailed = LocalizedStringResource(
        "app.preferences.general.language.relaunch.failed",
        defaultValue: "MacAMP could not relaunch itself. Quit and open it again to switch language.",
        comment: "Shown when the relaunch button could not restart the app, so the listener does it"
    )
}
