import Foundation

/// Copy of the Settings screen.
enum SettingsStrings {
    static let theme = LocalizedStringResource(
        "ios.settings.theme",
        defaultValue: "Theme",
        comment: "Setting: what the whole app looks like"
    )
    static let themeNeon = LocalizedStringResource(
        "ios.settings.theme.neon",
        defaultValue: "Neon",
        comment: "Theme: black or silver hi-fi with neon lights"
    )
    static let themeTube = LocalizedStringResource(
        "ios.settings.theme.tube",
        defaultValue: "Tubes",
        comment: "Theme: an old amplifier with vacuum tubes"
    )
    static let themeDetail = LocalizedStringResource(
        "ios.settings.theme.detail",
        defaultValue: "A hi-fi lit by neon, by night or by day, or a warm tube amplifier, which is always dark",
        comment: "What the two themes are"
    )
    static let appearance = LocalizedStringResource(
        "ios.settings.appearance",
        defaultValue: "Appearance",
        comment: "Setting: dark or light"
    )
    static let appearanceDetail = LocalizedStringResource(
        "ios.settings.appearance.detail",
        defaultValue: "The player stays dark in both.",
        comment: "What the appearance setting does not change"
    )
    static let night = LocalizedStringResource(
        "ios.settings.appearance.night",
        defaultValue: "Night",
        comment: "Appearance choice: dark"
    )
    static let day = LocalizedStringResource(
        "ios.settings.appearance.day",
        defaultValue: "Day",
        comment: "Appearance choice: light"
    )
    static let automatic = LocalizedStringResource(
        "ios.settings.appearance.automatic",
        defaultValue: "Automatic",
        comment: "Appearance choice: follow the settings of the iPhone or iPad"
    )
    static let artwork = LocalizedStringResource(
        "ios.settings.artwork",
        defaultValue: "Artwork behind the lists",
        comment: "Setting: how strongly the picture shows behind the lists"
    )
    static let artworkDetail = LocalizedStringResource(
        "ios.settings.artwork.detail",
        defaultValue: "The MacAMP picture, from none at all to in full.",
        comment: "What the artwork setting does"
    )
    static let timeOfNightDetail = LocalizedStringResource(
        "ios.settings.timeOfNight.detail",
        defaultValue: "The light in the picture changes with it.",
        comment: "What the time of night setting does"
    )
    static let coverColours = LocalizedStringResource(
        "ios.settings.coverColours",
        defaultValue: "Colours from the cover",
        comment: "Setting: the lights take the colours of the album cover"
    )
    static let coverColoursDetail = LocalizedStringResource(
        "ios.settings.coverColours.detail",
        defaultValue: "Meters, keys and lights take the colours of the album that is playing.",
        comment: "What the cover colours setting does"
    )
    static let musicLights = LocalizedStringResource(
        "ios.settings.musicLights",
        defaultValue: "Lights follow the music",
        comment: "Setting: the lights in the picture move with the sound"
    )
    static let musicLightsDetail = LocalizedStringResource(
        "ios.settings.musicLights.detail",
        defaultValue: "City windows show the level. The sun, neon and brake lights glow with it.",
        comment: "What the music lights setting does"
    )
    static let meters = LocalizedStringResource(
        "ios.settings.meters",
        defaultValue: "Moving meters",
        comment: "Setting: the level meters in the player"
    )
    static let metersDetail = LocalizedStringResource(
        "ios.settings.meters.detail",
        defaultValue: "The player shows the sound as it moves.",
        comment: "What the meters setting does"
    )
    static let presetDetail = LocalizedStringResource(
        "ios.settings.preset.detail",
        defaultValue: "The sound every song plays with.",
        comment: "What the equalizer preset setting does"
    )
    static let visualizerDetail = LocalizedStringResource(
        "ios.settings.visualizer.detail",
        defaultValue: "What it shows when you open it.",
        comment: "What the visualizer setting does"
    )
}
