import Foundation

/// Copy of the screen that shows a playlist as a cassette, and of the shelf of them.
enum PlaylistPageStrings {
    static let cassetteQuestion = LocalizedStringResource(
        "app.playlist.cassette.question",
        defaultValue: "How long is the drive?",
        comment: "Heading above a choice of cassette lengths (whole playlist, 46, 60 or 90 minutes). The playlist is drawn as a cassette for the car"
    )
    static let wholePlaylist = LocalizedStringResource(
        "app.playlist.cassette.all",
        defaultValue: "All",
        comment: "First choice of cassette length: a tape as long as the playlist. Stands in a row with '46 min', '60 min', '90 min', so as short as possible"
    )
    static func minutes(_ minutes: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.playlist.cassette.minutes",
            defaultValue: "\(minutes) min",
            comment: "Length of a cassette, e.g. '60 min'. As short as possible"
        )
    }

    static let wholeHint = LocalizedStringResource(
        "app.playlist.cassette.wholeHint",
        defaultValue: "The tape is as long as the playlist, with half of it on each side.",
        comment: "Explains the choice 'All' of the cassette lengths"
    )
    static let cassetteHint = LocalizedStringResource(
        "app.playlist.cassette.hint",
        defaultValue: "Songs fill side A, then side B. No song is cut in half when the tape turns.",
        comment: "Explains how a playlist is laid out on a cassette of a chosen length"
    )
    static let leftOverHint = LocalizedStringResource(
        "app.playlist.cassette.leftOverHint",
        defaultValue: "Songs that do not fit stay in the playlist. They wait at the end of the list.",
        comment: "Shown when a playlist is longer than the chosen cassette"
    )
    static let leftOver = LocalizedStringResource(
        "app.playlist.cassette.leftOver",
        defaultValue: "Not on this tape",
        comment: "Heading above the songs of a playlist that do not fit on the chosen cassette"
    )
    static func used(_ used: String, free: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.playlist.cassette.used",
            defaultValue: "\(used) used, \(free) free",
            comment: "How full one side of a cassette is. Both values are times such as '29:39'"
        )
    }

    /// `C60`, as printed on the cassettes themselves in every country.
    static func type(_ minutes: Int) -> String {
        "C\(minutes)"
    }

    static let rename = LocalizedStringResource(
        "app.playlist.clickToRename",
        defaultValue: "Rename this playlist",
        comment: "Tooltip and VoiceOver action of a playlist's name; a click lets the listener type a new one"
    )
    static func found(_ found: Int, of all: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.playlist.found",
            defaultValue: "\(found) of \(all)",
            comment: "How many songs of a playlist match the filter, e.g. '5 of 120'"
        )
    }

    static func count(_ count: Int) -> String {
        String(AttributedString(localized: LocalizedStringResource(
            "app.playlists.count",
            defaultValue: "^[\(count) playlist](inflect: true)",
            comment: "How many playlists there are, beside the title of their screen"
        )).inflected().characters)
    }
}
