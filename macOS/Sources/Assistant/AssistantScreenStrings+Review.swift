// AssistantScreenStrings+Review — a suggestion in the right panel, and the library check
import Foundation

extension AssistantScreenStrings {
    static let close = LocalizedStringResource(
        "app.assistant.review.close",
        defaultValue: "Decide later",
        comment: "Button: closes a suggestion, which stays on the assistant’s screen"
    )

    static let untick = LocalizedStringResource(
        "app.assistant.review.untick",
        defaultValue: "Untick what you don’t want.",
        comment: "Under a suggested playlist, whose songs have checkboxes"
    )

    static let savePlaylist = LocalizedStringResource(
        "app.assistant.review.savePlaylist",
        defaultValue: "Save playlist",
        comment: "Button: saves a suggested playlist"
    )

    static let saveChanges = LocalizedStringResource(
        "app.assistant.review.saveChanges",
        defaultValue: "Save changes",
        comment: "Button: applies a suggested change to a playlist"
    )

    static let saveName = LocalizedStringResource(
        "app.assistant.review.saveName",
        defaultValue: "Use this name",
        comment: "Button: gives a playlist the suggested name"
    )

    static func writeTags(count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.review.writeTags",
            defaultValue: "Write ^[\(count) tag](inflect: true)",
            comment: "Button: writes that many tags into the files"
        )
    }

    static let skip = LocalizedStringResource(
        "app.assistant.review.skip",
        defaultValue: "Skip",
        comment: "Button: leaves everything as it is and goes to the next suggestion"
    )

    static let onDisk = LocalizedStringResource(
        "app.assistant.review.onDisk",
        defaultValue: "This changes files on your disk, and MacAMP can’t undo it.",
        comment: "Above the button that writes tags into files"
    )

    static let organizeDetail = LocalizedStringResource(
        "app.assistant.review.organizeDetail",
        defaultValue: "This is what would change in the playlist.",
        comment: "Under the name of a playlist a change is suggested for"
    )

    static let newNameTitle = LocalizedStringResource(
        "app.assistant.review.newName",
        defaultValue: "A new name for the playlist",
        comment: "Title over a suggested playlist name"
    )

    static let tagsTitle = LocalizedStringResource(
        "app.assistant.review.tagsTitle",
        defaultValue: "Changes to your tags",
        comment: "Title over suggested tag changes"
    )

    static let tagsDetail = LocalizedStringResource(
        "app.assistant.review.tagsDetail",
        defaultValue: "What is crossed out is in the file now.",
        comment: "Under the title over suggested tag changes, which show old and new values"
    )

    static func genreTitle(_ genre: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.review.genreTitle",
            defaultValue: "Write \(genre) everywhere",
            comment: "Title: one spelling of a genre replaces the others"
        )
    }

    static let genreDetail = LocalizedStringResource(
        "app.assistant.review.genreDetail",
        defaultValue: """
        These songs turn up under their own genres in the genre menu. Written one way, they come together.
        """,
        comment: "Why one spelling of a genre should replace the others"
    )

    static let firstSong = LocalizedStringResource(
        "app.assistant.review.firstSong",
        defaultValue: "First song",
        comment: "Under the left end of the bars that show how lively each song is"
    )

    static let energy = LocalizedStringResource(
        "app.assistant.review.energy",
        defaultValue: "Energy",
        comment: "Under the bars that show how lively each song is"
    )

    static let lastSong = LocalizedStringResource(
        "app.assistant.review.lastSong",
        defaultValue: "Last song",
        comment: "Under the right end of the bars that show how lively each song is"
    )

    static let worthALook = LocalizedStringResource(
        "app.assistant.check.worthALook",
        defaultValue: "Worth a look in your library",
        comment: "Card on the assistant’s screen, beside the number of things the library check found"
    )

    static func playsItTwice(_ playlist: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.check.playsItTwice",
            defaultValue: "“\(playlist)” plays it twice.",
            comment: "A song is in this playlist twice"
        )
    }

    static func alsoWritten(_ spellings: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.check.alsoWritten",
            defaultValue: "Also written \(spellings).",
            comment: "Other spellings of a genre, e.g. ‘Also written Synth-wave and synth wave.’"
        )
    }

    static func missing(_ details: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.check.missing",
            defaultValue: "Missing: \(details)",
            comment: "What a song has no tag for, e.g. ‘Missing: genre, year’"
        )
    }

    static let addYourself = LocalizedStringResource(
        "app.assistant.check.addYourself",
        defaultValue: "Edit the tags of this song",
        comment: "Tooltip of a song with missing details; opens the tag editor"
    )
}
