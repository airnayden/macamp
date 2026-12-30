// LibraryGridStrings — user-facing copy for the Albums and Artists grid browsers.
//
// Every label resolves through a `LocalizedStringResource` with an English
// `defaultValue`; counts use automatic grammar agreement (`^[…](inflect: true)`)
// so "1 track" / "2 tracks" read correctly without a stringsdict. The dotted keys
// (`app.library.<area>.<element>`) are the handoff list for localization.
import Foundation

/// Localized copy for the Albums / Artists grids and their detail screens.
enum LibraryGridStrings {
    static let albumsTitle = LocalizedStringResource(
        "app.library.albums.title",
        defaultValue: "Albums",
        comment: "Navigation title for the Albums grid"
    )
    static let artistsTitle = LocalizedStringResource(
        "app.library.artists.title",
        defaultValue: "Artists",
        comment: "Navigation title for the Artists grid"
    )
    static let untitledAlbum = LocalizedStringResource(
        "app.library.album.untitled",
        defaultValue: "Untitled Album",
        comment: "Placeholder shown for an album with no title"
    )
    static let unknownArtist = LocalizedStringResource(
        "app.library.artist.unknown",
        defaultValue: "Unknown Artist",
        comment: "Placeholder shown for an artist with no name"
    )
    static let albumsEmpty = LocalizedStringResource(
        "app.library.albums.empty",
        defaultValue: "No albums yet",
        comment: "Empty-state message when the library has no albums"
    )
    static let albumsEmptyMessage = LocalizedStringResource(
        "app.library.albums.emptyMessage",
        defaultValue: "Add a folder of music and its albums show up here.",
        comment: "Shown on the Albums screen when the library has no albums, above an Add Folder button"
    )
    static let albumsUnnamed = LocalizedStringResource(
        "app.library.albums.unnamed",
        defaultValue: """
        None of your songs says which album it is from. MacAMP can look that up at MusicBrainz and write it into \
        the songs.
        """,
        comment: "Shown on the Albums screen when there are songs but no albums, above the button that looks them up"
    )
    static let lookUpAlbums = LocalizedStringResource(
        "app.library.albums.lookUp",
        defaultValue: "Look up the albums",
        comment: "Button on the empty Albums screen: asks MusicBrainz which albums the songs are from"
    )
    static let lookingUpAlbums = LocalizedStringResource(
        "app.library.albums.lookingUp",
        defaultValue: "Looking up the albums…",
        comment: "On the empty Albums screen while MusicBrainz is asked about the songs"
    )
    static let albumsNotFound = LocalizedStringResource(
        "app.library.albums.notFound",
        defaultValue: "No album was found for these songs. You can name it yourself: right-click a song, Edit Tags.",
        comment: "On the empty Albums screen after looking them up. 'Edit Tags' is the item of a song's context menu"
    )
    static let artistsEmptyMessage = LocalizedStringResource(
        "app.library.artists.emptyMessage",
        defaultValue: "Add a folder of music and its artists show up here.",
        comment: "Shown on the Artists screen when the library has no artists, above an Add Folder button"
    )
    static let artistsEmpty = LocalizedStringResource(
        "app.library.artists.empty",
        defaultValue: "No artists yet",
        comment: "Empty-state message when the library has no artists"
    )
    static let shuffle = LocalizedStringResource(
        "app.library.album.shuffle",
        defaultValue: "Shuffle",
        comment: "Button that plays the album's tracks in a shuffled order"
    )

    /// `String(localized:)` does NOT run `^[…](inflect: true)` morphology on an
    /// inline `defaultValue` (it returns raw markup); `AttributedString` does.
    private static func resolvedInflection(_ resource: LocalizedStringResource) -> String {
        String(AttributedString(localized: resource).characters)
    }

    static func trackCount(_ count: Int) -> String {
        resolvedInflection(LocalizedStringResource(
            "app.library.album.trackCount",
            defaultValue: "^[\(count) song](inflect: true)",
            comment: "Number of tracks on an album, e.g. '12 tracks'"
        ))
    }

    static func albumCount(_ count: Int) -> String {
        resolvedInflection(LocalizedStringResource(
            "app.library.artist.albumCount",
            defaultValue: "^[\(count) album](inflect: true)",
            comment: "Number of albums by an artist, e.g. '3 albums'"
        ))
    }

    static let sortByName = LocalizedStringResource(
        "app.library.sort.byName",
        defaultValue: "Sort by Name",
        comment: "Tooltip for the sort-by-name button in album/artist grids"
    )

    // MARK: Sorting

    static let sortAlbums = LocalizedStringResource(
        "app.library.albums.sort",
        defaultValue: "Sort albums",
        comment: "Tooltip of the menu that sorts the Albums screen"
    )
    static let orderAdded = LocalizedStringResource(
        "app.library.sort.added",
        defaultValue: "Date added",
        comment: "Choice in the album sort menu: by when the album was added to the library"
    )
    static let orderName = LocalizedStringResource(
        "app.library.sort.name",
        defaultValue: "Name",
        comment: "Choice in the album sort menu"
    )
    static let orderYear = LocalizedStringResource(
        "app.library.sort.year",
        defaultValue: "Year",
        comment: "Choice in the album sort menu: by release year"
    )
    static let fromA = LocalizedStringResource(
        "app.library.sort.fromA",
        defaultValue: "A to Z",
        comment: "Choice in the album sort menu: names in alphabetical order"
    )
    static let fromZ = LocalizedStringResource(
        "app.library.sort.fromZ",
        defaultValue: "Z to A",
        comment: "Choice in the album sort menu: names in reverse alphabetical order"
    )
    static let newestFirst = LocalizedStringResource(
        "app.library.sort.newestFirst",
        defaultValue: "Newest first",
        comment: "Choice in the album sort menu"
    )
    static let oldestFirst = LocalizedStringResource(
        "app.library.sort.oldestFirst",
        defaultValue: "Oldest first",
        comment: "Choice in the album sort menu"
    )

    // MARK: When albums were added

    static let addedToday = LocalizedStringResource(
        "app.library.added.today",
        defaultValue: "Added today",
        comment: "Heading above the albums added to the library today"
    )
    static let addedYesterday = LocalizedStringResource(
        "app.library.added.yesterday",
        defaultValue: "Added yesterday",
        comment: "Heading above the albums added to the library yesterday"
    )
    static let addedThisWeek = LocalizedStringResource(
        "app.library.added.thisWeek",
        defaultValue: "Earlier this week",
        comment: "Heading above the albums added this week, but not today or yesterday"
    )
    static let addedThisMonth = LocalizedStringResource(
        "app.library.added.thisMonth",
        defaultValue: "Earlier this month",
        comment: "Heading above the albums added this month, but not this week"
    )
    static let addedSomeTime = LocalizedStringResource(
        "app.library.added.unknown",
        defaultValue: "Added some time ago",
        comment: "Heading above albums whose date was never noted"
    )

    /// `Added in November 2026`.
    static func month(year: Int, month: Int) -> LocalizedStringResource {
        let date = Calendar.current.date(from: DateComponents(year: year, month: month)) ?? .now
        let name = date.formatted(.dateTime.month(.wide).year())
        return LocalizedStringResource(
            "app.library.added.month",
            defaultValue: "Added in \(name)",
            comment: "Heading above the albums added in an earlier month, e.g. 'Added in November 2026'"
        )
    }

    // MARK: Adding music

    static let adding = LocalizedStringResource(
        "app.library.adding",
        defaultValue: "Adding music.",
        comment: "Line above the albums while songs are being added to the library"
    )
    static func adding(from folder: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.library.addingFrom",
            defaultValue: "Adding music from \(folder).",
            comment: "Line above the albums while songs are being added. The argument is a folder's name"
        )
    }

    static let addingHint = LocalizedStringResource(
        "app.library.addingHint",
        defaultValue: "New albums show up here as they are found.",
        comment: "Follows 'Adding music from …'"
    )
    static func added(_ done: Int, of total: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.library.addedOf",
            defaultValue: "\(done) of \(total) songs",
            comment: "How many songs of an import are done, e.g. '26 of 40 songs'"
        )
    }

    // MARK: An artist's page

    static let allArtists = LocalizedStringResource(
        "app.library.artist.back",
        defaultValue: "All artists",
        comment: "Link above an artist's page, back to the list of artists"
    )
    static let mostPlayed = LocalizedStringResource(
        "app.library.artist.mostPlayed",
        defaultValue: "Most played",
        comment: "Heading above an artist's songs, the most played ones first"
    )
    static let songs = LocalizedStringResource(
        "app.library.artist.songs",
        defaultValue: "Songs",
        comment: "Heading above an artist's songs when none of them was played yet"
    )
    static let readMore = LocalizedStringResource(
        "app.library.artist.readMore",
        defaultValue: "Read more",
        comment: "Link after the first lines of a text about the artist; shows all of it"
    )
    static func played(_ times: Int) -> String {
        resolvedInflection(LocalizedStringResource(
            "app.library.artist.played",
            defaultValue: "You have played them ^[\(times) time](inflect: true).",
            comment: "On an artist's page, after how many songs there are: how often the listener played them"
        ))
    }

    /// `4 songs on 2 albums. You have played them 32 times.`
    static func summary(songs: Int, albums: Int, plays: Int) -> String {
        let count = SongListStrings.count(songs)
        let start = albums == 0 ? "\(count)." : String(localized: LocalizedStringResource(
            "app.library.artist.songsOnAlbums",
            defaultValue: "\(count) on \(albumCount(albums)).",
            comment: "On an artist's page. The arguments are ready-made counts, e.g. '4 songs on 2 albums.'"
        ))
        return plays == 0 ? start : "\(start) \(played(plays))"
    }
}
