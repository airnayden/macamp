import Foundation

/// Copy of the song lists.
enum SongListStrings {
    static let emptyTitle = LocalizedStringResource(
        "app.songs.empty.title",
        defaultValue: "No songs yet",
        comment: "Title of the Songs screen when the library is empty"
    )
    static let emptyMessage = LocalizedStringResource(
        "app.songs.empty.message",
        defaultValue: "Add a folder of music and its songs show up here.",
        comment: "Shown on the Songs screen when the library is empty, above an Add Folder button"
    )
    static let columnExtras = LocalizedStringResource(
        "app.songs.column.extras",
        defaultValue: "Extras",
        comment: "Heading above the small marks of a song: karaoke version, lyrics. At most about 8 letters"
    )
    static let columnPlays = LocalizedStringResource(
        "app.songs.column.plays",
        defaultValue: "Plays",
        comment: "Heading above how often each song was played. At most about 8 letters"
    )
    static let columnTime = LocalizedStringResource(
        "app.songs.column.time",
        defaultValue: "Time",
        comment: "Heading above how long each song is. At most about 8 letters"
    )
    static let columnYear = LocalizedStringResource(
        "app.songs.column.year",
        defaultValue: "Year",
        comment: "Heading above the year each song came out, and its name in the menu of columns. At most about 6 letters"
    )
    static let columnBPM = LocalizedStringResource(
        "app.songs.column.bpm",
        defaultValue: "BPM",
        comment: "Heading above the tempo of each song in beats per minute, and its name in the menu of columns. At most about 6 letters"
    )
    static let bpmHelp = LocalizedStringResource(
        "app.songs.column.bpm.help",
        defaultValue: "Beats per minute. Empty until a song is measured: Settings ▸ Assistant, “Tempo and energy”.",
        comment: "Hover tooltip of the BPM column heading in the song list. The three names are screens and a section in the app's settings"
    )
    static let columns = LocalizedStringResource(
        "app.songs.columns",
        defaultValue: "Columns",
        comment: "Heading of the menu that shows and hides the columns of the song list"
    )
    static let chooseColumns = LocalizedStringResource(
        "app.songs.columns.choose",
        defaultValue: "Choose columns",
        comment: "Tooltip and accessibility label of the small key beside the column headings of the song list"
    )
    static let standardColumns = LocalizedStringResource(
        "app.songs.columns.standard",
        defaultValue: "Standard columns",
        comment: "Menu item: show the columns the song list came with"
    )
    static let ownOrder = LocalizedStringResource(
        "app.songs.ownOrder",
        defaultValue: "Original order",
        comment: "Menu item: stop sorting by a column; search results go back to best match first, an artist's songs to most played first"
    )
    static let copy = LocalizedStringResource(
        "app.songs.copy",
        defaultValue: "Copy artist and title",
        comment: "Menu item of a song: copies 'Artist – Title' as text, one line per picked song"
    )
    static let findGenre = LocalizedStringResource(
        "app.songs.genre.find",
        defaultValue: "Find a genre",
        comment: "Prompt in the field above the list of genres"
    )
    static let noGenre = LocalizedStringResource(
        "app.songs.genre.none",
        defaultValue: "No such genre",
        comment: "Shown when no genre matches what was typed into the field above the list of genres"
    )
    static let sortHelp = LocalizedStringResource(
        "app.songs.sortHelp",
        defaultValue: "Sort by this column. Click again to turn the order round.",
        comment: "Hover tooltip of a column heading in the song list"
    )
    static let hasLyrics = LocalizedStringResource(
        "app.songs.hasLyrics",
        defaultValue: "Has lyrics",
        comment: "Tooltip and accessibility label of the mark on a song whose lyrics are saved"
    )
    static let select = LocalizedStringResource(
        "app.songs.select",
        defaultValue: "Select",
        comment: "Tooltip and accessibility label of the checkbox that picks a song"
    )
    static let playNext = LocalizedStringResource(
        "app.songs.selection.playNext",
        defaultValue: "Play next",
        comment: "Key in the bar that acts on the selected songs: play them after the current song"
    )
    static let addToPlaylist = LocalizedStringResource(
        "app.songs.selection.addToPlaylist",
        defaultValue: "Add to playlist",
        comment: "Key in the bar that acts on the selected songs"
    )
    static let editTags = LocalizedStringResource(
        "app.songs.selection.editTags",
        defaultValue: "Edit tags",
        comment: "Key in the bar that acts on the selected songs"
    )
    static let makeKaraoke = LocalizedStringResource(
        "app.songs.selection.makeKaraoke",
        defaultValue: "Make karaoke",
        comment: "Key in the bar that acts on the selected songs: create karaoke versions of them"
    )
    static let clearSelection = LocalizedStringResource(
        "app.songs.selection.clear",
        defaultValue: "Clear",
        comment: "Button in the bar that acts on the selected songs: select nothing"
    )
    static let genreMenu = LocalizedStringResource(
        "app.songs.genreMenu",
        defaultValue: "Genre",
        comment: "Accessibility label and tooltip of the menu that shows one genre of the list"
    )
    static let playAll = LocalizedStringResource(
        "app.songs.playAll",
        defaultValue: "Play all",
        comment: "The main button above a list of songs"
    )

    static let showAlbum = LocalizedStringResource(
        "app.songs.menu.showAlbum",
        defaultValue: "Show album",
        comment: "Menu item of a song: open the album it is on"
    )
    static let showArtist = LocalizedStringResource(
        "app.songs.menu.showArtist",
        defaultValue: "Show artist",
        comment: "Menu item of a song or an album: open its artist's page"
    )

    static let queuedToast = LocalizedStringResource(
        "app.songs.toast.queued",
        defaultValue: "Added to the queue",
        comment: "Toast after songs were dropped on the play queue"
    )

    static func addedToPlaylistToast(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.songs.toast.addedToPlaylist",
            defaultValue: "Added to “\(name)”",
            comment: "Toast shown after songs are added to a playlist; the value is its name"
        )
    }

    static func selected(_ count: Int) -> String {
        inflected(LocalizedStringResource(
            "app.songs.selected",
            defaultValue: "^[\(count) song](inflect: true) selected",
            comment: "How many songs are selected, in the bar that acts on them"
        ))
    }

    /// - Parameter locale: another language than MacAMP's own, for a phone that asks for one.
    static func count(_ count: Int, in locale: Locale? = nil) -> String {
        inflected(LocalizedStringResource(
            "app.songs.count",
            defaultValue: "^[\(count) song](inflect: true)",
            comment: "How many songs a list holds"
        ), in: locale)
    }

    /// `26 songs, 1 hour, 42 minutes`: what a list holds and how long it plays.
    static func summary(count: Int, seconds: Double, in locale: Locale? = nil) -> String {
        let songs = self.count(count, in: locale)
        guard let time = playingTime(seconds, in: locale) else { return songs }
        return String(localized: LocalizedStringResource(
            "app.songs.summary",
            defaultValue: "\(songs), \(time)",
            comment: "Line beside the title of a song list. First how many songs, then how long they play together, e.g. '26 songs, 1 hour, 42 minutes'"
        ).speaking(locale))
    }

    /// The two largest units that say something, `nil` under a minute. Shorter for a phone:
    /// `1h 42m`.
    static func playingTime(_ seconds: Double, in locale: Locale? = nil) -> String? {
        guard seconds.isFinite, seconds >= 60 else { return nil }
        let units: Set<Duration.UnitsFormatStyle.Unit> = [.days, .hours, .minutes]
        guard let locale else {
            return Duration.seconds(seconds).formatted(.units(allowed: units, width: .wide, maximumUnitCount: 2))
        }
        return Duration.seconds(seconds).formatted(
            .units(allowed: units, width: .narrow, maximumUnitCount: 2).locale(locale)
        )
    }

    private static func inflected(_ resource: LocalizedStringResource, in locale: Locale? = nil) -> String {
        String(AttributedString(localized: resource.speaking(locale)).inflected().characters)
    }
}
