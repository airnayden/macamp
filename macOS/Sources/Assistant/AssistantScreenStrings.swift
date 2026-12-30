// AssistantScreenStrings — the words of the assistant's screen and of its suggestions.
import Foundation

enum AssistantScreenStrings {
    static let askMore = LocalizedStringResource(
        "app.assistant.askMore",
        defaultValue: "Ask for a playlist, or about your music",
        comment: "Placeholder of the assistant’s field once a conversation has started"
    )

    static func answeredHere(_ provider: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.answeredHere",
            defaultValue: "Answered by \(provider) on this Mac. Nothing is sent out.",
            comment: "Under the assistant’s field. A program on this Mac answers, e.g. Ollama"
        )
    }

    static let change = LocalizedStringResource(
        "app.assistant.change",
        defaultValue: "Change",
        comment: "Link beside who answers; opens the assistant’s settings"
    )

    static let changeHelp = LocalizedStringResource(
        "app.assistant.change.help",
        defaultValue: "Choose who answers",
        comment: "Tooltip of the link beside who answers"
    )

    static let chipLoud = LocalizedStringResource(
        "app.assistant.chip.loud",
        defaultValue: "Quiet to loud, about 40 minutes",
        comment: "Example of what to ask. It is sent as it stands, so it has to be a natural request for a playlist"
    )

    static let chipMost = LocalizedStringResource(
        "app.assistant.chip.most",
        defaultValue: "What do I play most?",
        comment: "Example of what to ask. It is sent as it stands"
    )

    static func chipMore(artist: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.chip.more",
            defaultValue: "More like \(artist) that I don’t have",
            comment: "Example of what to ask. It is sent as it stands; the name of an artist is put in"
        )
    }

    static let chipTwice = LocalizedStringResource(
        "app.assistant.chip.twice",
        defaultValue: "Is anything in my library twice?",
        comment: "Example of what to ask. It is sent as it stands"
    )

    static let notSaved = LocalizedStringResource(
        "app.assistant.notSaved",
        defaultValue: "Not saved yet",
        comment: "A playlist the assistant suggests is only a suggestion so far"
    )

    static let lookAtIt = LocalizedStringResource(
        "app.assistant.lookAtIt",
        defaultValue: "Look at it",
        comment: "Button: shows a suggestion on the right"
    )

    static let lookAtThem = LocalizedStringResource(
        "app.assistant.lookAtThem",
        defaultValue: "Look at them",
        comment: "Button: opens the library check"
    )

    static let open = LocalizedStringResource(
        "app.assistant.open",
        defaultValue: "Open",
        comment: "Button: opens a playlist the assistant keeps up to date"
    )

    static let inLibrary = LocalizedStringResource(
        "app.assistant.inLibrary",
        defaultValue: "In your library",
        comment: "A song that was missing has been downloaded"
    )

    static let searchYouTube = LocalizedStringResource(
        "app.assistant.searchYouTube",
        defaultValue: "Search YouTube",
        comment: "Button: looks for a missing song in the browser"
    )

    static let downloadAll = LocalizedStringResource(
        "app.assistant.downloadAll",
        defaultValue: "Download all",
        comment: "Button: downloads every missing song in the list"
    )

    static let emptyMix = LocalizedStringResource(
        "app.assistant.mix.empty",
        defaultValue: "Fills up as you play music",
        comment: "Under a mix the assistant keeps up to date, while there is nothing in it yet"
    )
}
