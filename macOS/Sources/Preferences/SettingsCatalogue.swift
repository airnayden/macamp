// SettingsCatalogue — every setting there is, with its name and what it does.
//
// The rows of the Settings screen take their words from here, and so does whatever looks
// for a setting: the field at the top of that screen and the search panel. A row that is
// not in this list could not be found, so rows can only be made from it.
import Foundation
import Persistence

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, look, library, playback, downloads, karaoke, profiles, remote, intelligence

    var id: String {
        rawValue
    }

    var title: LocalizedStringResource {
        switch self {
        case .general: PreferencesStrings.tabGeneral
        case .look: SettingsStrings.look
        case .library: PreferencesStrings.tabLibrary
        case .playback: PreferencesStrings.tabPlayback
        case .downloads: PreferencesStrings.tabDownloads
        case .karaoke: PreferencesStrings.tabKaraoke
        case .profiles: SettingsStrings.listeners
        case .remote: SettingsStrings.remote
        case .intelligence: SettingsStrings.assistant
        }
    }
}

struct Setting: Identifiable, Hashable {
    let id: String
    let section: SettingsSection
    let title: LocalizedStringResource
    /// What it does, in a line. `nil` where the row says something that changes.
    let detail: LocalizedStringResource?
    /// Other words somebody might look for it by.
    let words: LocalizedStringResource?

    init(
        _ section: SettingsSection,
        _ id: String,
        _ title: LocalizedStringResource,
        _ detail: LocalizedStringResource? = nil,
        words: LocalizedStringResource? = nil
    ) {
        self.id = id
        self.section = section
        self.title = title
        self.detail = detail
        self.words = words
    }

    static func == (one: Setting, other: Setting) -> Bool {
        one.id == other.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - The settings

extension Setting {
    static let all: [Setting] = general + look + library + playback + downloads + karaoke
        + listeners + phoneRemote + assistant

    static let language = Setting(
        .general, "language", PreferencesStrings.language, PreferencesStrings.languageCaption
    )
    static let menuBarPlayer = Setting(
        .general, "menuBarPlayer", SettingsStrings.menuBarPlayer, SettingsStrings.menuBarPlayerDetail
    )
    static let updates = Setting(.general, "updates", PreferencesStrings.tabUpdates, SettingsStrings.updatesDetail)
    static let about = Setting(.general, "about", SettingsStrings.about)
    private static let general = [language, menuBarPlayer, updates, about]

    static let theme = Setting(
        .look, "theme", SettingsStrings.theme, SettingsStrings.themeDetail, words: SettingsStrings.themeWords
    )
    static let appearance = Setting(
        .look, "appearance", PreferencesStrings.appearance, SettingsStrings.appearanceDetail,
        words: SettingsStrings.appearanceWords
    )
    static let artwork = Setting(
        .look, "artwork", SettingsStrings.artwork, SettingsStrings.artworkDetail, words: SettingsStrings.artworkWords
    )
    static let timeOfNight = Setting(
        .look, "timeOfNight", SettingsStrings.timeOfNight, SettingsStrings.timeOfNightDetail
    )
    static let coverColours = Setting(
        .look, "coverColours", SettingsStrings.coverColours, SettingsStrings.coverColoursDetail
    )
    static let musicLights = Setting(
        .look, "musicLights", SettingsStrings.musicLights, SettingsStrings.musicLightsDetail
    )
    static let dimming = Setting(.look, "dimming", SettingsStrings.dimming, SettingsStrings.dimmingDetail)
    static let idleDrive = Setting(
        .look, "idleDrive", SettingsStrings.idleDrive, SettingsStrings.idleDriveDetail,
        words: SettingsStrings.idleDriveWords
    )
    static let meters = Setting(.look, "meters", SettingsStrings.meters, SettingsStrings.metersDetail)
    static let visualizerStart = Setting(
        .look, "visualizerStart", SettingsStrings.visualizerStart, SettingsStrings.visualizerStartDetail
    )
    private static let look = [
        theme, appearance, artwork, timeOfNight, coverColours, musicLights, dimming, idleDrive, meters,
        visualizerStart,
    ]

    static let folders = Setting(.library, "folders", FileAccessStrings.title, FileAccessStrings.description)
    static let enrich = Setting(
        .library, "enrich", SettingsStrings.enrich, SettingsStrings.enrichDetail, words: SettingsStrings.enrichWords
    )
    static let onlineInfo = Setting(
        .library, "onlineInfo", PreferencesStrings.onlineData, PreferencesStrings.onlineDataCaption
    )
    static let onlineLyrics = Setting(
        .library, "onlineLyrics", PreferencesStrings.onlineLyrics, PreferencesStrings.onlineLyricsCaption
    )
    static let onlineCovers = Setting(
        .library, "onlineCovers", PreferencesStrings.onlineCovers, PreferencesStrings.onlineCoversCaption
    )
    private static let library = [folders, enrich, onlineInfo, onlineLyrics, onlineCovers]
}

extension Setting {
    static let evenLoudness = Setting(
        .playback, "evenLoudness", SettingsStrings.evenLoudness, SettingsStrings.evenLoudnessDetail,
        words: SettingsStrings.evenLoudnessWords
    )
    static let measureLoudness = Setting(
        .playback, "measureLoudness", SettingsStrings.measureLoudness, words: SettingsStrings.evenLoudnessWords
    )
    static let noGaps = Setting(
        .playback, "noGaps", SettingsStrings.noGaps, SettingsStrings.noGapsDetail, words: SettingsStrings.noGapsWords
    )
    static let crossfeed = Setting(
        .playback, "crossfeed", PreferencesStrings.crossfeedSection, SettingsStrings.crossfeedDetail
    )
    static let output = Setting(
        .playback, "output", PreferencesStrings.outputCurrentDevice, SettingsStrings.outputDetail,
        words: SettingsStrings.outputWords
    )
    static let matchFile = Setting(
        .playback, "matchFile", SettingsStrings.matchFile, SettingsStrings.matchFileDetail,
        words: SettingsStrings.matchFileWords
    )
    static let startPreset = Setting(
        .playback, "startPreset", SettingsStrings.startPreset, SettingsStrings.startPresetDetail
    )
    static let sound = Setting(.playback, "sound", SettingsStrings.sound, SettingsStrings.soundDetail)
    private static let playback = [
        evenLoudness, measureLoudness, noGaps, crossfeed, output, matchFile, startPreset, sound,
    ]

    static let downloadsFolder = Setting(
        .downloads, "downloadsFolder", PreferencesStrings.downloadsDestination,
        PreferencesStrings.downloadsDestinationCaption
    )
    static let downloadsImport = Setting(
        .downloads, "downloadsImport", PreferencesStrings.downloadsAutoImport,
        PreferencesStrings.downloadsAutoImportCaption
    )
    static let downloadsFormat = Setting(
        .downloads, "downloadsFormat", PreferencesStrings.downloadsFormat, PreferencesStrings.downloadsFormatCaption
    )
    static let downloadsQuality = Setting(
        .downloads, "downloadsQuality", PreferencesStrings.downloadsQuality, PreferencesStrings.downloadsQualityHelp
    )
    static let downloadsAtOnce = Setting(
        .downloads, "downloadsAtOnce", PreferencesStrings.downloadsConcurrency,
        PreferencesStrings.downloadsConcurrencyCaption
    )
    static let downloadsEngine = Setting(.downloads, "downloadsEngine", PreferencesStrings.downloadsEngineVersion)
    private static let downloads = [
        downloadsFolder, downloadsImport, downloadsFormat, downloadsQuality, downloadsAtOnce, downloadsEngine,
    ]

    static let karaokeMode = Setting(
        .karaoke, "karaokeMode", PreferencesStrings.karaoke, PreferencesStrings.karaokeCaption
    )
    static let karaokeQuality = Setting(
        .karaoke, "karaokeQuality", PreferencesStrings.karaokeQuality, PreferencesStrings.karaokeQualityCaption
    )
    static let karaokeFolder = Setting(.karaoke, "karaokeFolder", PreferencesStrings.karaokeCacheDirectory)
    static let karaokeLimit = Setting(
        .karaoke, "karaokeLimit", PreferencesStrings.karaokePrune, PreferencesStrings.karaokePruneCaption
    )
    static let karaokeSpace = Setting(.karaoke, "karaokeSpace", PreferencesStrings.karaokeCacheSize)
    private static let karaoke = [karaokeMode, karaokeQuality, karaokeFolder, karaokeLimit, karaokeSpace]
}

extension Setting {
    static let separateListeners = Setting(
        .profiles, "separateListeners", SettingsStrings.separateListeners, SettingsStrings.separateListenersDetail,
        words: SettingsStrings.separateListenersWords
    )
    static let people = Setting(.profiles, "people", SettingsStrings.people, SettingsStrings.peopleDetail)
    static let moveListener = Setting(
        .profiles, "moveListener", SettingsStrings.moveListener, SettingsStrings.moveListenerDetail,
        words: SettingsStrings.moveListenerWords
    )
    private static let listeners = [separateListeners, people, moveListener]

    static let useRemote = Setting(
        .remote, "useRemote", SettingsStrings.phoneRemote, SettingsStrings.phoneRemoteDetail,
        words: SettingsStrings.phoneRemoteWords
    )
    static let phones = Setting(.remote, "phones", SettingsStrings.phones, SettingsStrings.phonesDetail)
    static let keepAwake = Setting(.remote, "keepAwake", SettingsStrings.keepAwake, SettingsStrings.keepAwakeDetail)
    static let awayFromHome = Setting(
        .remote, "awayFromHome", SettingsStrings.awayFromHome, SettingsStrings.awayFromHomeDetail,
        words: SettingsStrings.awayFromHomeWords
    )
    private static let phoneRemote = [useRemote, phones, keepAwake, awayFromHome]

    static let useAssistant = Setting(
        .intelligence, "useAssistant", SettingsStrings.useAssistant, SettingsStrings.useAssistantDetail,
        words: SettingsStrings.useAssistantWords
    )
    static let whoAnswers = Setting(
        .intelligence, "whoAnswers", SettingsStrings.whoAnswers, SettingsStrings.whoAnswersDetail,
        words: SettingsStrings.whoAnswersWords
    )
    static let abilities = Setting(.intelligence, "abilities", SettingsStrings.abilities)
    static let pressPlay = Setting(
        .intelligence, "pressPlay", SettingsStrings.pressPlay, SettingsStrings.pressPlayDetail
    )
    static let webMusic = Setting(
        .intelligence, "webMusic", SettingsStrings.webMusic, SettingsStrings.webMusicDetail
    )
    static let tempo = Setting(.intelligence, "tempo", SettingsStrings.tempo, words: SettingsStrings.tempoWords)
    static let otherApps = Setting(
        .intelligence, "otherApps", SettingsStrings.otherApps, SettingsStrings.otherAppsDetail,
        words: SettingsStrings.otherAppsWords
    )
    static let moreTools = Setting(
        .intelligence, "moreTools", SettingsStrings.moreTools, SettingsStrings.moreToolsDetail
    )
    private static let assistant = [
        useAssistant, whoAnswers, abilities, pressPlay, webMusic, tempo, otherApps, moreTools,
    ]
}

// MARK: - Finding one

extension Setting {
    /// The settings that have every word looked for, or the start of it, in their name, in
    /// what they do, or among the other words for them; `nil` when nothing is looked for.
    static func matching(_ text: String, in settings: [Setting] = all) -> Set<Setting>? {
        let looked = text.searchWords
        guard !looked.isEmpty else { return nil }
        return Set(settings.filter { setting in
            let own = [setting.title, setting.detail, setting.words, setting.section.title]
                .compactMap { $0.map { String(localized: $0) } }
                .flatMap(\.searchWords)
            return looked.allSatisfy { word in own.contains { $0.hasPrefix(word) } }
        })
    }
}
