import Foundation

/// Copy of the panel on the right of the window.
enum RightPanelStrings {
    static let tabs = LocalizedStringResource(
        "app.panel.tabs",
        defaultValue: "Side panel",
        comment: "VoiceOver name of the row of tabs above the panel on the right"
    )
    static let album = LocalizedStringResource(
        "app.panel.album",
        defaultValue: "Album",
        comment: "Tab of the right panel with the songs of the picked album. One short word"
    )
    static let about = LocalizedStringResource(
        "app.panel.about",
        defaultValue: "About this song",
        comment: "Tab of the right panel with everything known about the playing song. At most about 15 letters"
    )
    static let editQueue = LocalizedStringResource(
        "app.panel.editQueue",
        defaultValue: "Edit queue",
        comment: "Button beside 'Up next' in the right panel; opens the screen with the whole play queue"
    )
    static let yourListening = LocalizedStringResource(
        "app.panel.about.listening",
        defaultValue: "Your listening",
        comment: "Heading above how often and when the listener played this song"
    )
    static let replayed = LocalizedStringResource(
        "app.panel.about.replayed",
        defaultValue: "Parts you replay",
        comment: "Heading above a curve showing which parts of the song the listener plays most"
    )
    static let details = LocalizedStringResource(
        "app.panel.about.details",
        defaultValue: "Details",
        comment: "Heading above the song's genre, year, track number and the like"
    )
    static let looksUp = LocalizedStringResource(
        "app.panel.about.looksUp",
        defaultValue: "Looking for something to read about it",
        comment: "Shown while a description of the song, artist and album is fetched from the internet"
    )

    /// `Disc 2`: a heading between the songs of an album that has several.
    static func disc(_ number: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.panel.album.disc",
            defaultValue: "Disc \(number)",
            comment: "Heading above the songs of one disc of an album"
        )
    }
}
