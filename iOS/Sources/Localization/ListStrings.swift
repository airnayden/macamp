import Foundation

/// Copy the redesign added to the lists, the library and the playlists.
extension MacAMPStrings {
    static let settingsLook = LocalizedStringResource(
        "ios.settings.section.look",
        defaultValue: "Look",
        comment: "Heading of the part of Settings about what the app looks like"
    )
    static let openPlayer = LocalizedStringResource(
        "ios.player.open",
        defaultValue: "Opens the player",
        comment: "VoiceOver hint of the strip with the song that plays"
    )
    static let nowPlayingIndicator = LocalizedStringResource(
        "ios.nowPlaying.indicator",
        defaultValue: "Now playing",
        comment: "Accessibility name of the small moving bars on the song that plays"
    )
    static let favourite = LocalizedStringResource(
        "ios.favourite",
        defaultValue: "Favourite",
        comment: "Accessibility name of the heart on a song"
    )
    static let addFavourite = LocalizedStringResource(
        "ios.favourite.add",
        defaultValue: "Add to favourites",
        comment: "Menu item of a song"
    )
    static let removeFavourite = LocalizedStringResource(
        "ios.favourite.remove",
        defaultValue: "Remove from favourites",
        comment: "Menu item of a song"
    )
    static let songPlayNext = LocalizedStringResource(
        "ios.song.playNext",
        defaultValue: "Play next",
        comment: "Menu item of a song: play it after the current song"
    )
    static let songAddToQueue = LocalizedStringResource(
        "ios.song.addToQueue",
        defaultValue: "Add to queue",
        comment: "Menu item of a song: play it once everything already in the queue has played"
    )
    static let genre = LocalizedStringResource(
        "ios.library.genre",
        defaultValue: "Genre",
        comment: "Menu that shows one genre of the library"
    )
    static let sortBy = LocalizedStringResource(
        "ios.library.sortBy",
        defaultValue: "Sort by",
        comment: "Menu that puts the songs in another order"
    )
    static let mostPlayed = LocalizedStringResource(
        "ios.library.sort.mostPlayed",
        defaultValue: "Most played",
        comment: "Order of the songs: the ones played most often first"
    )
    static let libraryEmptyTitle = LocalizedStringResource(
        "ios.library.empty.title",
        defaultValue: "No music yet",
        comment: "Title of the library when it is empty"
    )
    static let libraryEmptyMessage = LocalizedStringResource(
        "ios.library.empty.message",
        defaultValue: "Tap the plus above to add songs or whole folders from Files.",
        comment: "Shown when the library is empty. The plus is a button in the top right corner"
    )
    static let searchClear = LocalizedStringResource(
        "ios.search.clear",
        defaultValue: "Clear search",
        comment: "Accessibility name of the button that empties the search field"
    )
    static let driveQuestion = LocalizedStringResource(
        "ios.playlist.cassette.question",
        defaultValue: "How long is the drive?",
        comment: "Heading above a choice of cassette lengths (whole playlist, 46, 60 or 90 minutes). The playlist is drawn as a cassette for the car"
    )
    static let driveAll = LocalizedStringResource(
        "ios.playlist.cassette.all",
        defaultValue: "All",
        comment: "First choice of cassette length: a tape as long as the playlist. Stands in a row with '46 min', '60 min', '90 min', so as short as possible"
    )
    static let notOnTape = LocalizedStringResource(
        "ios.playlist.cassette.leftOver",
        defaultValue: "Not on this tape",
        comment: "Heading above the songs of a playlist that do not fit on the chosen cassette"
    )

    static func minutes(_ minutes: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "ios.playlist.cassette.minutes",
            defaultValue: "\(minutes) min",
            comment: "Length of a cassette, e.g. '60 min'. As short as possible"
        )
    }

    static func timeFree(_ time: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "ios.playlist.cassette.free",
            defaultValue: "\(time) free",
            comment: "How much still fits on one side of a cassette. The placeholder is a time such as 1:23"
        )
    }
}
