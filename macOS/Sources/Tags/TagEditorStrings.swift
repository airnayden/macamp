// TagEditorStrings — localized copy for the macOS tag editor.
//
// Extends the shell's ``MacAMPStrings`` enum so every user-facing string in the
// tag editor is a `LocalizedStringResource` key with an English `defaultValue` —
// never a bare literal — keeping the editor localization-clean and
// `check-hardcoded-strings` safe. Keys follow the shell's `app.tags.<element>`
// namespace (the iOS shell uses `ios.tags.*`; the two catalogs are separate).
import Foundation

extension MacAMPStrings {
    // MARK: Context-menu entry points

    /// Row context-menu item that opens the editor for a single track.
    static let tagsMenuSingle = LocalizedStringResource(
        "app.tags.menu.single",
        defaultValue: "Edit Tags…",
        comment: "Context-menu item that opens the tag editor for one track"
    )

    /// Row context-menu item that opens the editor for the multi-selection.
    static func tagsMenuMulti(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.tags.menu.multi",
            defaultValue: "Edit Tags for \(count) Items…",
            comment: "Context-menu item that opens the batch tag editor for N selected tracks"
        )
    }

    // MARK: Editor titles

    /// Sheet title when editing one track.
    static let tagsEditorTitleSingle = LocalizedStringResource(
        "app.tags.title.single",
        defaultValue: "Edit tags",
        comment: "Title of the single-track tag editor sheet"
    )

    /// Sheet title when editing several tracks at once.
    static func tagsEditorTitleMulti(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.tags.title.multi",
            defaultValue: "Edit ^[\(count) song](inflect: true)",
            comment: "Title of the batch tag editor sheet"
        )
    }

    // MARK: Field labels

    static let tagsFieldTitle = LocalizedStringResource(
        "app.tags.field.title",
        defaultValue: "Title",
        comment: "Tag editor field label for the track title"
    )
    static let tagsFieldArtist = LocalizedStringResource(
        "app.tags.field.artist",
        defaultValue: "Artist",
        comment: "Tag editor field label for the track artist"
    )
    static let tagsFieldAlbum = LocalizedStringResource(
        "app.tags.field.album",
        defaultValue: "Album",
        comment: "Tag editor field label for the album title"
    )
    static let tagsFieldAlbumArtist = LocalizedStringResource(
        "app.tags.field.albumArtist",
        defaultValue: "Album artist",
        comment: "Tag editor field label for the album artist"
    )
    static let tagsFieldGenre = LocalizedStringResource(
        "app.tags.field.genre",
        defaultValue: "Genre",
        comment: "Tag editor field label for the genre"
    )
    static let tagsFieldComposer = LocalizedStringResource(
        "app.tags.field.composer",
        defaultValue: "Composer",
        comment: "Tag editor field label for the composer"
    )
    static let tagsFieldYear = LocalizedStringResource(
        "app.tags.field.year",
        defaultValue: "Year",
        comment: "Tag editor field label for the release year"
    )
    static let tagsFieldTrackNumber = LocalizedStringResource(
        "app.tags.field.trackNumber",
        defaultValue: "Track number",
        comment: "Tag editor field label for the track number"
    )
    static let tagsFieldDiscNumber = LocalizedStringResource(
        "app.tags.field.discNumber",
        defaultValue: "Disc number",
        comment: "Tag editor field label for the disc number"
    )

    /// Placeholder shown for a batch field whose tracks disagree.
    static let tagsMultipleValues = LocalizedStringResource(
        "app.tags.multipleValues",
        defaultValue: "Several values",
        comment: "Placeholder for a batch tag field whose selected tracks hold different values"
    )

    // MARK: Artwork controls

    static let tagsArtworkReplace = LocalizedStringResource(
        "app.tags.artwork.replace",
        defaultValue: "Choose picture…",
        comment: "Button that picks a new cover image"
    )
    static let tagsArtworkRemove = LocalizedStringResource(
        "app.tags.artwork.remove",
        defaultValue: "Remove cover",
        comment: "Button that clears the embedded cover art"
    )
    static let tagsArtworkNone = LocalizedStringResource(
        "app.tags.artwork.none",
        defaultValue: "No artwork",
        comment: "Caption shown when a track carries no embedded cover art"
    )
    static let tagsArtworkDropHint = LocalizedStringResource(
        "app.tags.artwork.dropHint",
        defaultValue: "Or drop a picture on it.",
        comment: "Under the button that picks a new cover, below the cover itself"
    )
    static let tagsArtworkBatchNote = LocalizedStringResource(
        "app.tags.artwork.batchNote",
        defaultValue: "The cover changes for all of them.",
        comment: "Note clarifying that batch artwork edits affect all selected tracks"
    )

    // MARK: Read-only gating

    static let tagsReadOnlyMessage = LocalizedStringResource(
        "app.tags.readOnly.message",
        defaultValue: "These files can’t be written — they may be missing, locked, or in a format MacAMP can’t tag.",
        comment: "Explanation shown when the selected file(s) cannot be written on macOS"
    )

    // MARK: Toolbar + results

    static let tagsSave = LocalizedStringResource(
        "app.tags.action.save",
        defaultValue: "Save",
        comment: "Button that writes the edited tags"
    )
    static func tagsSaveChanges(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.tags.action.saveChanges",
            defaultValue: "Save ^[\(count) change](inflect: true)",
            comment: "Button that writes the edited tags; the number is that of the changed fields"
        )
    }

    static let tagsCancel = LocalizedStringResource(
        "app.tags.action.cancel",
        defaultValue: "Cancel",
        comment: "Button that dismisses the editor without saving"
    )
    static let tagsResultTitle = LocalizedStringResource(
        "app.tags.result.title",
        defaultValue: "Couldn’t save some songs",
        comment: "Alert title shown when one or more tracks failed to write"
    )
    static let tagsResultDismiss = LocalizedStringResource(
        "app.tags.result.dismiss",
        defaultValue: "OK",
        comment: "Button that dismisses the batch-write result alert"
    )

    /// Summary of a batch write: how many succeeded and how many failed.
    static func tagsResultMessage(succeeded: Int, failed: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.tags.result.message",
            defaultValue: "\(succeeded) updated, \(failed) failed.",
            comment: "Alert body summarizing a batch tag write outcome"
        )
    }

    // MARK: Online auto-fill

    static let tagsAutoFill = LocalizedStringResource(
        "app.tags.autoFill.button",
        defaultValue: "Find details online",
        comment: "Button that fetches missing tag fields from the MusicBrainz online database"
    )
    static let tagsAutoFillHelp = LocalizedStringResource(
        "app.tags.autoFill.help",
        defaultValue: "Looks the song up on MusicBrainz and fills in what is empty",
        comment: "Tooltip explaining the Auto-fill button"
    )
    static let tagsAutoFillNoMatch = LocalizedStringResource(
        "app.tags.autoFill.noMatch",
        defaultValue: "No match found",
        comment: "Toast shown when MusicBrainz has no match for the track"
    )
}
