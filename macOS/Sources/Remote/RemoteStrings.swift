// RemoteStrings — the words of the page on the phone. The page itself holds none: it is sent
// these in the phone's language, see `RemoteWords`.
import Foundation

enum RemoteStrings {
    static let now = LocalizedStringResource(
        "app.remote.now",
        defaultValue: "Now",
        comment: "Tab of the phone remote with the song that plays. Very short: five tabs share the width of a phone"
    )
    static let tabNext = LocalizedStringResource(
        "app.remote.tab.next",
        defaultValue: "Up next",
        comment: "Tab of the phone remote with the songs that follow. Very short: five tabs share the width of a phone"
    )
    static let tabLists = LocalizedStringResource(
        "app.remote.tab.lists",
        defaultValue: "Playlists",
        comment: "Tab of the phone remote. Very short, a word like “Lists” will do: five tabs share the width of a phone"
    )
    static let find = LocalizedStringResource(
        "app.remote.find",
        defaultValue: "Search",
        comment: "Tab of the phone remote that searches the library. Very short: five tabs share the width of a phone"
    )
    static let nothingPlays = LocalizedStringResource(
        "app.remote.nothingPlays",
        defaultValue: "Nothing is playing",
        comment: "Phone remote: in place of a song"
    )
    static let nothingPlaysHint = LocalizedStringResource(
        "app.remote.nothingPlaysHint",
        defaultValue: "Start a playlist or look for a song.",
        comment: "Phone remote: under “Nothing is playing”"
    )
    static let repeatSong = LocalizedStringResource(
        "app.remote.repeatSong",
        defaultValue: "Repeat song",
        comment: "Key of the phone remote while the one song repeats. Short: it shares a line with Shuffle"
    )
    static let showSong = LocalizedStringResource(
        "app.remote.showSong",
        defaultValue: "Show the song that plays",
        comment: "Phone remote, for VoiceOver: a press on the song at the bottom goes back to it"
    )
    static let noPlaylists = LocalizedStringResource(
        "app.remote.noPlaylists",
        defaultValue: "No playlists yet. The ones you make on the Mac show up here.",
        comment: "Phone remote: in place of the playlists"
    )
    static let allPlaylists = LocalizedStringResource(
        "app.remote.allPlaylists",
        defaultValue: "All playlists",
        comment: "Phone remote, for VoiceOver: back from one playlist"
    )
    static let quickKey = LocalizedStringResource(
        "app.remote.quickKey",
        defaultValue: "Quick key",
        comment: "Key beside a playlist on the phone remote: gives it a key of its own on the first page. Short"
    )
    static let quickKeyHint = LocalizedStringResource(
        "app.remote.quickKeyHint",
        defaultValue: "Puts this playlist on a key of the first page",
        comment: "Phone remote, for VoiceOver: what “Quick key” does"
    )
    static let showMore = LocalizedStringResource(
        "app.remote.showMore",
        defaultValue: "Show more",
        comment: "Phone remote: under a long list that is not shown to its end"
    )
    static let searchPrompt = LocalizedStringResource(
        "app.remote.searchPrompt",
        defaultValue: "Song, artist or album",
        comment: "Phone remote: in the empty search field"
    )
    static let noMatch = LocalizedStringResource(
        "app.remote.noMatch",
        defaultValue: "Nothing in the library matches.",
        comment: "Phone remote: a search found nothing"
    )
    static let hertz = LocalizedStringResource(
        "app.remote.hertz",
        defaultValue: "hertz",
        comment: "Phone remote, for VoiceOver: the unit of a fader of the equalizer, read after its number"
    )
    static let addSong = LocalizedStringResource(
        "app.remote.addSong",
        defaultValue: "Add this song to a playlist or the queue",
        comment: "Phone remote, for VoiceOver: the plus beside a song"
    )
    static let addToQueue = LocalizedStringResource(
        "app.remote.addToQueue",
        defaultValue: "Add to queue",
        comment: "Key of the phone remote. Short: it shares a line with Play next"
    )
    static let alreadyThere = LocalizedStringResource(
        "app.remote.alreadyThere",
        defaultValue: "Already there",
        comment: "Phone remote: under a playlist the song is in"
    )
    static let done = LocalizedStringResource(
        "app.remote.done",
        defaultValue: "Done",
        comment: "Phone remote: closes what is open"
    )
    static let playsNext = LocalizedStringResource(
        "app.remote.playsNext",
        defaultValue: "Plays next",
        comment: "Phone remote: said after a song was put right behind the playing one"
    )
    static let typeCode = LocalizedStringResource(
        "app.remote.typeCode",
        defaultValue: "Type the code from the Mac",
        comment: "Phone remote: heading over the six digits, on a phone that is new"
    )
    static let typeCodeHint = LocalizedStringResource(
        "app.remote.typeCodeHint",
        defaultValue: "MacAMP shows it when you press “Add a phone” in its settings.",
        comment: "Phone remote: where the code is. The quoted words are the name of a key on the Mac"
    )
    static let noCode = LocalizedStringResource(
        "app.remote.noCode",
        defaultValue: "The Mac shows no code now. Open MacAMP’s settings there, then “Phone remote”, and press “Add a phone”.",
        comment: "Phone remote: a code was typed, but the Mac has none out. The quoted words are names on the Mac"
    )
    static let tooManyWrong = LocalizedStringResource(
        "app.remote.tooManyWrong",
        defaultValue: "Too many wrong codes. Wait 5 minutes, or press “New code” on the Mac.",
        comment: "Phone remote: codes are refused for a while. The quoted words are a key on the Mac"
    )
    static let deleteDigit = LocalizedStringResource(
        "app.remote.deleteDigit",
        defaultValue: "Delete the last digit",
        comment: "Phone remote, for VoiceOver: a key under the digits"
    )
    static let connected = LocalizedStringResource(
        "app.remote.connected",
        defaultValue: "This phone can now control MacAMP",
        comment: "Phone remote: said once after the right code"
    )
    static let lost = LocalizedStringResource(
        "app.remote.lost",
        defaultValue: "Can’t reach the Mac",
        comment: "Phone remote: heading while the Mac does not answer"
    )
    static let lostHint = LocalizedStringResource(
        "app.remote.lostHint",
        defaultValue: "This page connects again by itself as soon as it can. Music that was playing goes on without it.",
        comment: "Phone remote: under “Can’t reach the Mac”"
    )
    static let lostWifi = LocalizedStringResource(
        "app.remote.lostWifi",
        defaultValue: "Is this phone on the same Wi-Fi as the Mac?",
        comment: "Phone remote: first thing to check"
    )
    static let lostAwake = LocalizedStringResource(
        "app.remote.lostAwake",
        defaultValue: "Is the Mac awake, with MacAMP open?",
        comment: "Phone remote: second thing to check"
    )
    static let lostOff = LocalizedStringResource(
        "app.remote.lostOff",
        defaultValue: "Is the phone remote still switched on in MacAMP’s settings?",
        comment: "Phone remote: third thing to check"
    )
    static let tryAgain = LocalizedStringResource(
        "app.remote.tryAgain",
        defaultValue: "Try again now",
        comment: "Phone remote: key under the things to check"
    )
    static let connectedAgain = LocalizedStringResource(
        "app.remote.connectedAgain",
        defaultValue: "Connected again",
        comment: "Phone remote: said when the Mac answers again"
    )
    static let failed = LocalizedStringResource(
        "app.remote.failed",
        defaultValue: "That didn’t work. Try once more.",
        comment: "Phone remote: said when the Mac refused what was asked"
    )

    /// - Parameter tries: how many more codes may be typed.
    static func wrongCode(triesLeft tries: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.remote.wrongCode",
            defaultValue: "That isn’t the code. ^[\(tries) try](inflect: true) left.",
            comment: "Phone remote: a wrong code was typed; the value is how many more may be tried, 1 to 4"
        )
    }

    /// - Parameter mac: what this Mac is called.
    static func playing(on mac: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.remote.playingOn",
            defaultValue: "Playing on \(mac)",
            comment: "Phone remote: line at the top while music plays; the value is the name of the Mac"
        )
    }

    static func paused(on mac: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.remote.pausedOn",
            defaultValue: "Paused on \(mac)",
            comment: "Phone remote: line at the top while the music is paused; the value is the name of the Mac"
        )
    }

    static func looking(for mac: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.remote.lookingFor",
            defaultValue: "Looking for \(mac)",
            comment: "Phone remote: line at the top while the Mac does not answer; the value is its name"
        )
    }

    /// - Parameter name: the playlist the music comes from.
    static func from(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.remote.from",
            defaultValue: "From “\(name)”",
            comment: "Phone remote: heading over the songs that come next; the value is the name of a playlist"
        )
    }
}
