// RemoteWords — what the page on the phone says, in the phone's language and not the Mac's.
import DesignSystem
import Foundation

extension LocalizedStringResource {
    /// The same words in another language; `nil` leaves them in the app's.
    func speaking(_ locale: Locale?) -> LocalizedStringResource {
        guard let locale else { return self }
        var other = self
        other.locale = locale
        return other
    }
}

/// The language a browser asked for, as far as MacAMP speaks it.
struct RemoteLanguage: Equatable {
    let locale: Locale

    /// - Parameter accepted: the browser's `Accept-Language`, such as `de-AT,de;q=0.9,en;q=0.8`.
    init(accepted: String?, bundle: Bundle = .main) {
        let wanted = Self.wishes(in: accepted ?? "")
        let spoken = bundle.localizations.filter { $0 != "Base" && $0 != "pseudo" }
        let best = Bundle.preferredLocalizations(from: spoken, forPreferences: wanted + ["en"]).first
        locale = Locale(identifier: best ?? "en")
    }

    /// The languages a browser lists, the dearest first.
    private static func wishes(in header: String) -> [String] {
        var wishes: [(name: String, weight: Double)] = []
        for part in header.split(separator: ",") {
            let pieces = part.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let name = pieces.first, !name.isEmpty, name != "*" else { continue }
            let weight = pieces.dropFirst().first { $0.hasPrefix("q=") }.flatMap { Double($0.dropFirst(2)) }
            wishes.append((name, weight ?? 1))
        }
        // The order in the list decides between two of the same weight.
        return wishes.enumerated()
            .sorted { ($1.element.weight, $0.offset) < ($0.element.weight, $1.offset) }
            .map(\.element.name)
    }

    func text(_ words: LocalizedStringResource) -> String {
        String(localized: words.speaking(locale))
    }
}

/// Everything the page can say, by the name its script knows it under.
enum RemoteWords {
    /// - Parameter mac: what this Mac is called.
    static func all(in language: RemoteLanguage, mac: String) -> [String: String] {
        let named: Words = [
            ("playing", RemoteStrings.playing(on: mac)),
            ("paused", RemoteStrings.paused(on: mac)),
            ("looking", RemoteStrings.looking(for: mac)),
        ]
        var words = ["language": language.locale.identifier]
        for group in [named, tabs, player, lists, search, sound, adding, connecting, troubles] {
            for (name, text) in group {
                words[name] = language.text(text)
            }
        }
        return words
    }

    private typealias Words = [(String, LocalizedStringResource)]

    private static let tabs: Words = [
        ("now", RemoteStrings.now),
        ("next", RemoteStrings.tabNext),
        ("lists", RemoteStrings.tabLists),
        ("find", RemoteStrings.find),
        ("sound", MacAMPStrings.playerSound),
    ]

    private static let player: Words = [
        ("silent", RemoteStrings.nothingPlays),
        ("silentHint", RemoteStrings.nothingPlaysHint),
        ("play", DesignSystemStrings.transportPlay),
        ("pause", DesignSystemStrings.transportPause),
        ("previous", DesignSystemStrings.transportPrevious),
        ("following", DesignSystemStrings.transportNext),
        ("shuffle", DesignSystemStrings.transportShuffle),
        ("repeat", DesignSystemStrings.transportRepeat),
        ("repeatSong", RemoteStrings.repeatSong),
        ("place", DesignSystemStrings.seekLabel),
        ("volume", DesignSystemStrings.volumeLabel),
        ("mute", MacAMPStrings.playerMute),
        ("unmute", MacAMPStrings.playerUnmute),
        ("love", FavouritesStrings.add),
        ("unlove", FavouritesStrings.remove),
        ("showSong", RemoteStrings.showSong),
    ]

    private static let lists: Words = [
        ("queue", NowPlayingStrings.queued),
        ("afterThat", NowPlayingStrings.afterThat),
        ("nothingNext", NowPlayingStrings.nothingNext),
        ("repeatsSong", NowPlayingStrings.repeatsSong),
        ("noLists", RemoteStrings.noPlaylists),
        ("noSongs", MacAMPStrings.playlistTracksEmptyTitle),
        ("allLists", RemoteStrings.allPlaylists),
        ("key", RemoteStrings.quickKey),
        ("keyHint", RemoteStrings.quickKeyHint),
        ("more", RemoteStrings.showMore),
    ]

    private static let search: Words = [
        ("ask", RemoteStrings.searchPrompt),
        ("clear", SongListStrings.clearSelection),
        ("favourites", FavouritesStrings.title),
        ("noMatch", RemoteStrings.noMatch),
    ]

    private static let sound: Words = [
        ("equalizer", MacAMPStrings.playerEqualizer),
        ("custom", MacAMPStrings.eqCustom),
        ("hertz", RemoteStrings.hertz),
    ]

    private static let adding: Words = [
        ("add", RemoteStrings.addSong),
        ("playNext", SongListStrings.playNext),
        ("enqueue", RemoteStrings.addToQueue),
        ("addTo", SongListStrings.addToPlaylist),
        ("there", RemoteStrings.alreadyThere),
        ("done", RemoteStrings.done),
        ("close", MacAMPStrings.playerClose),
        ("playsNext", RemoteStrings.playsNext),
        ("queued", SongListStrings.queuedToast),
    ]

    private static let connecting: Words = [
        ("code", RemoteStrings.typeCode),
        ("codeHint", RemoteStrings.typeCodeHint),
        ("noCode", RemoteStrings.noCode),
        ("blocked", RemoteStrings.tooManyWrong),
        ("delete", RemoteStrings.deleteDigit),
        ("welcome", RemoteStrings.connected),
    ]

    private static let troubles: Words = [
        ("lost", RemoteStrings.lost),
        ("lostHint", RemoteStrings.lostHint),
        ("lostWifi", RemoteStrings.lostWifi),
        ("lostAwake", RemoteStrings.lostAwake),
        ("lostOff", RemoteStrings.lostOff),
        ("again", RemoteStrings.tryAgain),
        ("back", RemoteStrings.connectedAgain),
        ("failed", RemoteStrings.failed),
    ]
}
