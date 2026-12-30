import Foundation

/// The words of the search panel.
enum SearchStrings {
    static let prompt = LocalizedStringResource(
        "app.search.everything",
        defaultValue: "Search everything",
        comment: "Placeholder of the search field, which finds songs, albums, artists, playlists, lyrics and commands"
    )
    static let help = LocalizedStringResource(
        "app.search.help",
        defaultValue: "Find songs, albums, artists, playlists and words in lyrics (⌘F)",
        comment: "Tooltip of the search field in the sidebar"
    )
    static let menuItem = LocalizedStringResource(
        "app.search.menuItem",
        defaultValue: "Search…",
        comment: "Menu item that opens the search panel"
    )
    static let songs = LocalizedStringResource(
        "app.search.group.songs",
        defaultValue: "Songs",
        comment: "Heading above the songs a search found"
    )
    static let places = LocalizedStringResource(
        "app.search.group.places",
        defaultValue: "Artists, albums and playlists",
        comment: "Heading above the artists, albums and playlists a search found"
    )
    static let inLyrics = LocalizedStringResource(
        "app.search.group.lyrics",
        defaultValue: "In the lyrics",
        comment: "Heading above songs whose lyrics contain the words looked for"
    )
    static let doSomething = LocalizedStringResource(
        "app.search.group.commands",
        defaultValue: "Do something",
        comment: "Heading above commands in the search panel, such as opening the equalizer"
    )
    static let showAll = LocalizedStringResource(
        "app.search.showAll",
        defaultValue: "Show all songs",
        comment: "Link beside the found songs when there are more of them than shown"
    )
    static let showList = LocalizedStringResource(
        "app.search.showList",
        defaultValue: "Show as a list",
        comment: "Link beside the found songs that opens them as a full song list"
    )
    static let nothingFound = LocalizedStringResource(
        "app.search.nothing",
        defaultValue: "Nothing found",
        comment: "Shown in the search panel when nothing matches"
    )
    static let nothingFoundHint = LocalizedStringResource(
        "app.search.nothing.hint",
        defaultValue: "Try fewer letters, or a word from the lyrics.",
        comment: "Advice under “Nothing found” in the search panel"
    )
    static let artist = LocalizedStringResource(
        "app.search.kind.artist",
        defaultValue: "Artist",
        comment: "Says that a search result is an artist"
    )
    static let album = LocalizedStringResource(
        "app.search.kind.album",
        defaultValue: "Album",
        comment: "Says that a search result is an album"
    )
    static let playlistKind = LocalizedStringResource(
        "app.search.kind.playlist",
        defaultValue: "Playlist",
        comment: "Says that a search result is a playlist"
    )
    static let playFromHere = LocalizedStringResource(
        "app.search.playFromHere",
        defaultValue: "Play from here",
        comment: "Beside a line of lyrics: plays the song from the moment the line is sung"
    )

    static func song(_ title: String, by artist: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.search.songBy",
            defaultValue: "\(title) by \(artist)",
            comment: "Under a line of lyrics: the song it is from and who sings it"
        )
    }
}

// MARK: - Commands

extension SearchStrings {
    static let sound = LocalizedStringResource(
        "app.search.command.sound",
        defaultValue: "Open Sound",
        comment: "Command that opens the equalizer. “Sound” is the name of the button in the player bar"
    )
    static let soundDetail = LocalizedStringResource(
        "app.search.command.sound.detail",
        defaultValue: "Equalizer and balance",
        comment: "Explains the command “Open Sound”"
    )
    static let crossfeedOn = LocalizedStringResource(
        "app.search.command.crossfeed.on",
        defaultValue: "Turn on crossfeed",
        comment: "Command that lets a little of each stereo side into the other ear"
    )
    static let crossfeedOff = LocalizedStringResource(
        "app.search.command.crossfeed.off",
        defaultValue: "Turn off crossfeed",
        comment: "Command that switches crossfeed off again"
    )
    static let crossfeedDetail = LocalizedStringResource(
        "app.search.command.crossfeed.detail",
        defaultValue: "Softer on headphones",
        comment: "Explains crossfeed in a few words"
    )
    static let karaoke = LocalizedStringResource(
        "app.search.command.karaoke",
        defaultValue: "Sing karaoke",
        comment: "Command that opens the songs ready for karaoke"
    )
    static let karaokeDetail = LocalizedStringResource(
        "app.search.command.karaoke.detail",
        defaultValue: "Songs with the voice removed",
        comment: "Explains the command “Sing karaoke”"
    )
    static let drive = LocalizedStringResource(
        "app.search.command.drive",
        defaultValue: "Start Night drive",
        comment: "Command that opens the full player on its picture of a drive through the city at night"
    )
    static let driveDetail = LocalizedStringResource(
        "app.search.command.drive.detail",
        defaultValue: "The city at night, moving with the music",
        comment: "Explains the command “Start Night drive”"
    )
    static let player = LocalizedStringResource(
        "app.search.command.player",
        defaultValue: "Open the full player",
        comment: "Command that opens the playing song over the whole window"
    )
    static let playerDetail = LocalizedStringResource(
        "app.search.command.player.detail",
        defaultValue: "The playing song as a cassette, with its lyrics",
        comment: "Explains the command “Open the full player”"
    )
    static let visualizer = LocalizedStringResource(
        "app.search.command.visualizer",
        defaultValue: "Show the visualizer",
        comment: "Command that opens the full player on its moving picture of the sound"
    )
    static let visualizerDetail = LocalizedStringResource(
        "app.search.command.visualizer.detail",
        defaultValue: "Bars, waves and sparks that move with the music",
        comment: "Explains the command “Show the visualizer”"
    )
    static let lyrics = LocalizedStringResource(
        "app.search.command.lyrics",
        defaultValue: "Show the lyrics",
        comment: "Command that opens the lyrics of the playing song beside the list"
    )
    static let lyricsDetail = LocalizedStringResource(
        "app.search.command.lyrics.detail",
        defaultValue: "Words of the playing song, beside the list",
        comment: "Explains the command “Show the lyrics”"
    )
    static let download = LocalizedStringResource(
        "app.search.command.download",
        defaultValue: "Download music",
        comment: "Command that opens the Downloads screen"
    )
    static let downloadDetail = LocalizedStringResource(
        "app.search.command.download.detail",
        defaultValue: "From a YouTube link",
        comment: "Explains the command “Download music”"
    )
    static let playlist = LocalizedStringResource(
        "app.search.command.playlist",
        defaultValue: "Make a playlist",
        comment: "Command that makes a new, empty playlist"
    )
    static let playlistDetail = LocalizedStringResource(
        "app.search.command.playlist.detail",
        defaultValue: "A new tape to fill with songs",
        comment: "Explains the command “Make a playlist”; playlists look like cassette tapes"
    )
    static let folderDetail = LocalizedStringResource(
        "app.search.command.folder.detail",
        defaultValue: "Bring music on this Mac into the library",
        comment: "Explains the command that adds a folder of music"
    )
    static let profile = LocalizedStringResource(
        "app.search.command.profile",
        defaultValue: "Switch listener",
        comment: "Command that opens the choice of who is listening"
    )
    static let profileDetail = LocalizedStringResource(
        "app.search.command.profile.detail",
        defaultValue: "Everyone has their own favourites and playlists",
        comment: "Explains the command “Switch listener”"
    )
    static let settings = LocalizedStringResource(
        "app.search.command.settings",
        defaultValue: "Open Settings",
        comment: "Command that opens the Settings"
    )
    static let settingsDetail = LocalizedStringResource(
        "app.search.command.settings.detail",
        defaultValue: "Look, sound output, library and karaoke",
        comment: "Explains the command “Open Settings”"
    )
    static let settingDetail = LocalizedStringResource(
        "app.search.command.setting.detail",
        defaultValue: "Go to this setting",
        comment: "Explains a command named after a setting, such as “Crossfeed”"
    )
    static let screenDetail = LocalizedStringResource(
        "app.search.command.screen.detail",
        defaultValue: "Go to this screen",
        comment: "Explains a command named after a screen, such as “Albums”"
    )
}
