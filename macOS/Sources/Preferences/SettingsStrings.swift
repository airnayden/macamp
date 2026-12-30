// SettingsStrings — the names of the settings, and the line that says what each one does.
//
// Written for somebody who has never read a manual: what happens, in the words one would
// use to a friend. Names that already existed elsewhere are used from there.
import Foundation

enum SettingsStrings {
    static let find = LocalizedStringResource(
        "app.settings.find",
        defaultValue: "Find a setting",
        comment: "Settings: the prompt of the field that finds a setting"
    )

    static let nothingFound = LocalizedStringResource(
        "app.settings.nothingFound",
        defaultValue: "No setting is called that",
        comment: "Settings: nothing matches what was typed"
    )

    static let nothingFoundHint = LocalizedStringResource(
        "app.settings.nothingFoundHint",
        defaultValue: "Try another word for it.",
        comment: "Settings: advice when no setting matches"
    )

    static let sections = LocalizedStringResource(
        "app.settings.sections",
        defaultValue: "Kinds of settings",
        comment: "Settings: names the list of sections for VoiceOver"
    )

    static let menuItem = LocalizedStringResource(
        "app.settings.menuItem",
        defaultValue: "Settings…",
        comment: "The app menu item that opens Settings"
    )

    static let look = LocalizedStringResource(
        "app.settings.section.look",
        defaultValue: "Look",
        comment: "Settings section: appearance, artwork and lights"
    )

    static let listeners = LocalizedStringResource(
        "app.settings.section.listeners",
        defaultValue: "Listeners",
        comment: "Settings section: the people who use the app"
    )

    static let assistant = LocalizedStringResource(
        "app.settings.section.assistant",
        defaultValue: "Assistant",
        comment: "Settings section: the assistant"
    )

    static let menuBarPlayer = LocalizedStringResource(
        "app.settings.menuBarPlayer",
        defaultValue: "Player in the menu bar",
        comment: "Setting: a small player in the menu bar"
    )

    static let menuBarPlayerDetail = LocalizedStringResource(
        "app.settings.menuBarPlayer.detail",
        defaultValue: "A small player stays there when the window is closed.",
        comment: "What the menu bar setting does"
    )

    static let updatesDetail = LocalizedStringResource(
        "app.settings.updates.detail",
        defaultValue: "Beta gets new things first, and may have more bugs.",
        comment: "What the update channel setting does"
    )

    static let about = LocalizedStringResource(
        "app.settings.about",
        defaultValue: "About MacAMP",
        comment: "Setting row: the version and the licence of the app"
    )

    static let openSource = LocalizedStringResource(
        "app.settings.openSource",
        defaultValue: "Open source…",
        comment: "Button: shows the open source parts of the app and their licences"
    )

    static let theme = LocalizedStringResource(
        "app.settings.theme",
        defaultValue: "Theme",
        comment: "Setting: what the whole app looks like"
    )
    static let themeNeon = LocalizedStringResource(
        "app.settings.theme.neon",
        defaultValue: "Neon",
        comment: "Theme: black or silver hi-fi with neon lights"
    )
    static let themeTube = LocalizedStringResource(
        "app.settings.theme.tube",
        defaultValue: "Tubes",
        comment: "Theme: an old amplifier with vacuum tubes"
    )
    static let themeDetail = LocalizedStringResource(
        "app.settings.theme.detail",
        defaultValue: "A hi-fi lit by neon, by night or by day, or a warm tube amplifier, which is always dark",
        comment: "What the two themes are"
    )
    static let themeWords = LocalizedStringResource(
        "app.settings.theme.words",
        defaultValue: "skin, style, vacuum tubes, valves, amplifier, retro, look",
        comment: "Extra words the theme setting is found by, separated by commas"
    )

    static let appearanceDetail = LocalizedStringResource(
        "app.settings.appearance.detail",
        defaultValue: "Now playing stays dark in both.",
        comment: "What the appearance setting does not change"
    )

    static let night = LocalizedStringResource(
        "app.settings.appearance.night",
        defaultValue: "Night",
        comment: "Appearance choice: dark"
    )

    static let day = LocalizedStringResource(
        "app.settings.appearance.day",
        defaultValue: "Day",
        comment: "Appearance choice: light"
    )

    static let sameAsMac = LocalizedStringResource(
        "app.settings.appearance.system",
        defaultValue: "Same as the Mac",
        comment: "Appearance choice: follow the system"
    )

    static let appearanceWords = LocalizedStringResource(
        "app.settings.appearance.words",
        defaultValue: "dark mode, light mode, theme, black, white",
        comment: "Extra words the appearance setting is found by, separated by commas"
    )

    static let artwork = LocalizedStringResource(
        "app.settings.artwork",
        defaultValue: "Artwork behind the lists",
        comment: "Setting: how strongly the picture shows behind the lists"
    )

    static let artworkDetail = LocalizedStringResource(
        "app.settings.artwork.detail",
        defaultValue: "It is always darker behind the words, so they stay easy to read.",
        comment: "What the artwork setting never changes"
    )

    static let artworkPlain = LocalizedStringResource(
        "app.settings.artwork.plain",
        defaultValue: "Plain",
        comment: "The end of the fader without a picture"
    )

    static let artworkFull = LocalizedStringResource(
        "app.settings.artwork.full",
        defaultValue: "Full picture",
        comment: "The end of the fader with the whole picture"
    )

    static let artworkWords = LocalizedStringResource(
        "app.settings.artwork.words",
        defaultValue: "background, wallpaper, transparency, city",
        comment: "Extra words the artwork setting is found by, separated by commas"
    )

    static let timeOfNight = LocalizedStringResource(
        "app.settings.timeOfNight",
        defaultValue: "Time of night",
        comment: "Setting: the light in the picture"
    )

    static let timeOfNightDetail = LocalizedStringResource(
        "app.settings.timeOfNight.detail",
        defaultValue: "The light in the picture changes with it.",
        comment: "What the time of night setting does"
    )

    static let coverColours = LocalizedStringResource(
        "app.settings.coverColours",
        defaultValue: "Colours from the cover",
        comment: "Setting: the lights take the colours of the album cover"
    )

    static let coverColoursDetail = LocalizedStringResource(
        "app.settings.coverColours.detail",
        defaultValue: "Meters, keys and lights take the colours of the album that is playing.",
        comment: "What the cover colours setting does"
    )

    static let musicLights = LocalizedStringResource(
        "app.settings.musicLights",
        defaultValue: "Lights follow the music",
        comment: "Setting: the lights in the picture move with the sound"
    )

    static let musicLightsDetail = LocalizedStringResource(
        "app.settings.musicLights.detail",
        defaultValue: "City windows show the level. The sun, neon and brake lights glow with it.",
        comment: "What the music lights setting does"
    )

    static let dimming = LocalizedStringResource(
        "app.settings.dimming",
        defaultValue: "Dim it while I browse",
        comment: "Setting: the picture darkens while the pointer is on a list"
    )

    static let dimmingDetail = LocalizedStringResource(
        "app.settings.dimming.detail",
        defaultValue: "A bright picture steps back when you point at a list.",
        comment: "What the dimming setting does. No per cent sign: before a letter it is taken for a placeholder"
    )

    static let idleDrive = LocalizedStringResource(
        "app.settings.idleDrive",
        defaultValue: "Night drive when idle",
        comment: "Setting: Night drive opens by itself when nobody uses the app"
    )

    static let idleDriveDetail = LocalizedStringResource(
        "app.settings.idleDrive.detail",
        defaultValue: "After two minutes only the picture and the lyrics stay, until you move the pointer.",
        comment: "What the idle setting does"
    )

    static let idleDriveWords = LocalizedStringResource(
        "app.settings.idleDrive.words",
        defaultValue: "screen saver, full screen",
        comment: "Extra words the idle setting is found by, separated by commas"
    )

    static let meters = LocalizedStringResource(
        "app.settings.meters",
        defaultValue: "Moving meters",
        comment: "Setting: the level meters in the player"
    )

    static let metersDetail = LocalizedStringResource(
        "app.settings.meters.detail",
        defaultValue: "The player bar and Now playing show the sound as it moves.",
        comment: "What the meters setting does"
    )

    static let visualizerStart = LocalizedStringResource(
        "app.settings.visualizerStart",
        defaultValue: "Visualizer",
        comment: "Setting: what the visualizer shows when it opens"
    )

    static let visualizerStartDetail = LocalizedStringResource(
        "app.settings.visualizerStart.detail",
        defaultValue: "What it shows when you open it.",
        comment: "What the visualizer setting does"
    )
}
