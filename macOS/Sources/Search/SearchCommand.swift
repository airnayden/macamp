// SearchCommand — what the search panel can do rather than find: open a screen, start a
// drive, switch something on. Found by any word of its name or of its explanation.
import DesignSystem
import SwiftUI
import ViewModels

struct SearchCommand: Identifiable {
    let id: String
    let title: String
    let detail: String
    let run: @MainActor () -> Void
    private let named: [String]
    /// Those of the name, of the explanation, and others it is found by.
    private let words: [String]

    init(
        _ id: String,
        _ title: LocalizedStringResource,
        _ detail: LocalizedStringResource,
        words: [LocalizedStringResource?] = [],
        run: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.title = String(localized: title)
        self.detail = String(localized: detail)
        self.run = run
        named = self.title.searchWords
        let others = words.compactMap { $0.map { String(localized: $0) } }
        self.words = ([self.title, self.detail] + others).joined(separator: " ").searchWords
    }

    /// The commands that have every word looked for, or the start of it, in their name or
    /// their explanation; those that have them in the name first.
    static func matching(_ text: String, in commands: [SearchCommand]) -> [SearchCommand] {
        let words = text.searchWords
        func has(_ own: [String]) -> Bool {
            words.allSatisfy { word in own.contains { $0.hasPrefix(word) } }
        }
        let named = commands.filter { has($0.named) }
        let names = Set(named.map(\.id))
        return named + commands.filter { !names.contains($0.id) && has($0.words) }
    }
}

/// The commands for one opening of the panel, each made once: with all the settings there are
/// some hundred texts to look up, far too many for every letter that is typed.
@MainActor
final class SearchCommandList {
    private let commands: SearchCommands
    private lazy var suggested = commands.suggested
    private lazy var all = commands.all

    init(_ commands: SearchCommands) {
        self.commands = commands
    }

    func matching(_ text: String) -> [SearchCommand] {
        text.searchWords.isEmpty ? suggested : SearchCommand.matching(text, in: all)
    }
}

/// Everything the panel can do right now. Karaoke and the assistant are only offered where
/// they are switched on.
@MainActor
struct SearchCommands {
    let environment: AppEnvironment
    let settings: AppSettings
    let nav: NavigationModel
    let newPlaylist: @MainActor () -> Void

    /// Offered before anything is typed.
    var suggested: [SearchCommand] {
        [download, playlist, drive, sound]
    }

    var all: [SearchCommand] {
        [download, playlist, drive, player, visualizer, sound, crossfeed, lyrics, addFolder, profile, preferences]
            + karaoke + screens + single
    }

    private var download: SearchCommand {
        SearchCommand("download", SearchStrings.download, SearchStrings.downloadDetail) {
            nav.sidebar = .fixed(.downloads)
            nav.asksForDownloadLink = true
        }
    }

    private var playlist: SearchCommand {
        SearchCommand("playlist", SearchStrings.playlist, SearchStrings.playlistDetail, run: newPlaylist)
    }

    private var drive: SearchCommand {
        SearchCommand("drive", SearchStrings.drive, SearchStrings.driveDetail) { openPlayer(.drive) }
    }

    private var player: SearchCommand {
        SearchCommand("player", SearchStrings.player, SearchStrings.playerDetail) { openPlayer(.cassette) }
    }

    private var visualizer: SearchCommand {
        SearchCommand("visualizer", SearchStrings.visualizer, SearchStrings.visualizerDetail) {
            openPlayer(.visualizer)
        }
    }

    private func openPlayer(_ mode: NowPlayingMode) {
        nav.nowPlaying.mode = mode
        withAnimation(.easeInOut(duration: 0.3)) { nav.showNowPlayingOverlay = true }
    }

    private var sound: SearchCommand {
        SearchCommand("sound", SearchStrings.sound, SearchStrings.soundDetail) {
            nav.openSound()
        }
    }

    private var crossfeed: SearchCommand {
        let model = environment.crossfeed
        let title = model.preferences.isEnabled ? SearchStrings.crossfeedOff : SearchStrings.crossfeedOn
        return SearchCommand("crossfeed", title, SearchStrings.crossfeedDetail) {
            model.preferences.isEnabled.toggle()
        }
    }

    private var lyrics: SearchCommand {
        SearchCommand("lyrics", SearchStrings.lyrics, SearchStrings.lyricsDetail) {
            nav.closeNowPlaying()
            nav.revealRightPanel(.lyrics)
        }
    }

    private var addFolder: SearchCommand {
        SearchCommand("folder", MacAMPStrings.helpAddFolder, SearchStrings.folderDetail) {
            Task { await environment.libraryAccess.requestAccess() }
        }
    }

    private var profile: SearchCommand {
        SearchCommand("profile", SearchStrings.profile, SearchStrings.profileDetail) {
            withAnimation(.easeInOut(duration: 0.3)) { nav.showProfileOverlay = true }
        }
    }

    private var preferences: SearchCommand {
        SearchCommand("settings", SearchStrings.settings, SearchStrings.settingsDetail) { nav.openSettings(.general) }
    }

    /// Every single setting, which opens its page where it is.
    private var single: [SearchCommand] {
        Setting.all.map { setting in
            SearchCommand(
                "setting.\(setting.id)", setting.title, SearchStrings.settingDetail,
                words: [setting.detail, setting.words]
            ) { nav.openSetting(setting) }
        }
    }

    private var hasKaraoke: Bool {
        settings.karaokeEnabled && environment.karaokeRender != nil
    }

    private var karaoke: [SearchCommand] {
        guard hasKaraoke else { return [] }
        return [SearchCommand("karaoke", SearchStrings.karaoke, SearchStrings.karaokeDetail) { go(to: .karaoke) }]
    }

    private var screens: [SearchCommand] {
        var sections: [LibrarySection] = [
            .allTracks,
            .albums,
            .artists,
            .favourites,
            .lyrics,
            .playlists,
            .stats,
            .queue,
        ]
        if hasKaraoke { sections.append(.karaokeQueue) }
        if settings.intelligenceEnabled { sections.append(.assistant) }
        return sections.map { section in
            SearchCommand("screen.\(section.rawValue)", section.label, SearchStrings.screenDetail) { go(to: section) }
        }
    }

    private func go(to section: LibrarySection) {
        nav.closeNowPlaying()
        nav.sidebar = .fixed(section)
    }
}
