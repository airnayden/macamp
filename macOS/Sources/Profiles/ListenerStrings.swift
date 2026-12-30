// ListenerStrings — the words of “Who’s listening?” that nothing else says.
import Foundation

enum ListenerStrings {
    static let footnote = LocalizedStringResource(
        "app.listeners.footnote",
        defaultValue: "Everyone has their own folders, favourites, plays and playlists.",
        comment: "At the foot of the “Who’s listening?” screen"
    )

    static let erase = LocalizedStringResource(
        "app.listeners.pin.erase",
        defaultValue: "Delete the last character",
        comment: "Key on the PIN pad"
    )

    static let noPIN = LocalizedStringResource(
        "app.listeners.pin.none",
        defaultValue: "No PIN",
        comment: "Shown in the empty PIN field of the listener editor"
    )

    static let photo = LocalizedStringResource(
        "app.listeners.photo",
        defaultValue: "Use a photo…",
        comment: "Button: picks a picture for a listener"
    )
}
