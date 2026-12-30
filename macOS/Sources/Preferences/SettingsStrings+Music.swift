// SettingsStrings+Music — the names of the settings for the library and for playback.
import Foundation

extension SettingsStrings {
    static let enrich = LocalizedStringResource(
        "app.settings.enrich",
        defaultValue: "Fill in missing details",
        comment: "Setting: look up missing tags when songs are added"
    )

    static let enrichDetail = LocalizedStringResource(
        "app.settings.enrich.detail",
        defaultValue: """
        When songs are added, their missing details and lyrics are looked up at MusicBrainz and LRCLIB.
        """,
        comment: "What the enrichment setting does"
    )

    static let enrichWords = LocalizedStringResource(
        "app.settings.enrich.words",
        defaultValue: "metadata, tags, enrich",
        comment: "Extra words the enrichment setting is found by, separated by commas"
    )

    static let evenLoudness = LocalizedStringResource(
        "app.settings.evenLoudness",
        defaultValue: "Even loudness",
        comment: "Setting: ReplayGain"
    )

    static let evenLoudnessDetail = LocalizedStringResource(
        "app.settings.evenLoudness.detail",
        defaultValue: "Quiet and loud songs play at the same level.",
        comment: "What the even loudness setting does"
    )

    static let evenLoudnessAlbum = LocalizedStringResource(
        "app.settings.evenLoudness.album",
        defaultValue: "Album",
        comment: "Even loudness choice: by album"
    )

    static let evenLoudnessSong = LocalizedStringResource(
        "app.settings.evenLoudness.song",
        defaultValue: "Song",
        comment: "Even loudness choice: by song"
    )

    static let evenLoudnessWords = LocalizedStringResource(
        "app.settings.evenLoudness.words",
        defaultValue: "ReplayGain, volume, normalization",
        comment: "Extra words the even loudness setting is found by, separated by commas"
    )

    static let measureLoudness = LocalizedStringResource(
        "app.settings.measureLoudness",
        defaultValue: "Measure the loudness",
        comment: "Setting row: measures the loudness of every song"
    )

    static let noGaps = LocalizedStringResource(
        "app.settings.noGaps",
        defaultValue: "No gaps between songs",
        comment: "Setting: gapless playback"
    )

    static let noGapsDetail = LocalizedStringResource(
        "app.settings.noGaps.detail",
        defaultValue: "Live albums and mixes run together.",
        comment: "What the gapless setting does"
    )

    static let noGapsWords = LocalizedStringResource(
        "app.settings.noGaps.words",
        defaultValue: "gapless, silence, pause",
        comment: "Extra words the gapless setting is found by, separated by commas"
    )

    static let crossfeedDetail = LocalizedStringResource(
        "app.settings.crossfeed.detail",
        defaultValue: "Makes headphones sound more like speakers.",
        comment: "What the crossfeed setting does"
    )

    static let outputDetail = LocalizedStringResource(
        "app.settings.output.detail",
        defaultValue: "Pick one to keep MacAMP on it, whatever the rest of the Mac uses.",
        comment: "What the output setting does"
    )

    static let outputWords = LocalizedStringResource(
        "app.settings.output.words",
        defaultValue: "output, device, speakers, headphones, audio",
        comment: "Extra words the output setting is found by, separated by commas"
    )

    static let matchFile = LocalizedStringResource(
        "app.settings.matchFile",
        defaultValue: "Match the file",
        comment: "Setting: the output takes the sample rate of the file"
    )

    static let matchFileDetail = LocalizedStringResource(
        "app.settings.matchFile.detail",
        defaultValue: """
        The output switches to the sample rate of the song you start. Songs that follow without a gap keep \
        it.
        """,
        comment: "What the match the file setting does"
    )

    static let matchFileWords = LocalizedStringResource(
        "app.settings.matchFile.words",
        defaultValue: "sample rate, kHz, bit perfect, quality",
        comment: "Extra words the match the file setting is found by, separated by commas"
    )

    static let startPreset = LocalizedStringResource(
        "app.settings.startPreset",
        defaultValue: "Equalizer at the start",
        comment: "Setting: the equalizer preset used when the app starts"
    )

    static let startPresetDetail = LocalizedStringResource(
        "app.settings.startPreset.detail",
        defaultValue: "MacAMP starts with this preset.",
        comment: "What the start preset setting does"
    )

    static let sound = LocalizedStringResource(
        "app.settings.sound",
        defaultValue: "Equalizer, balance and headphones",
        comment: "Setting row: leads to the Sound screen"
    )

    static let soundDetail = LocalizedStringResource(
        "app.settings.sound.detail",
        defaultValue: "These are on the Sound screen.",
        comment: "Where the equalizer is"
    )

    static let openSound = LocalizedStringResource(
        "app.settings.openSound",
        defaultValue: "Open Sound",
        comment: "Button: opens the Sound screen"
    )

    static let downloadsEngineUnknown = LocalizedStringResource(
        "app.settings.downloadsEngine.unknown",
        defaultValue: "MacAMP can’t tell which version it has.",
        comment: "In place of the version of the download engine when it could not be read"
    )
}
