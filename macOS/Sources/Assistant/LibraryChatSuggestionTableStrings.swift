// LibraryChatSuggestionTableStrings — every word the suggestion TABLE says.
//
// An extension rather than more of `LibraryChatStrings.swift`, which is at 381 lines
// against SwiftLint's strict 400-line ceiling — the same reason
// `LibraryChatSuggestionSelection.swift` carries the download surface's own copy, and
// the same reason `LibraryChatSuggestionKeys.swift` exists at all.
//
// ── A STATUS IS COPY, A PROGRESS FRACTION IS NOT ─────────────────────────────
//
// Every status renders a localized sentence. The `.downloading` percentage is drawn as
// a bar and a number of its own, never interpolated into the sentence: a number formatted
// into copy is a number a locale cannot re-format.
import Foundation

extension LibraryChatStrings {
    /// Downloads this one row, without touching the ticks.
    static let suggestionDownloadAction = LocalizedStringResource(
        "app.assistant.chat.download.row",
        defaultValue: "Download",
        comment: "Button on a suggestion row that downloads that one song"
    )

    static let suggestionDownloadRowHelp = LocalizedStringResource(
        "app.assistant.chat.download.rowHelp",
        defaultValue: "Download this song to your downloads folder.",
        comment: "Tooltip of the button that downloads one song from a suggestion row"
    )

    /// Names WHICH song the row's Download button asks for, so VoiceOver reads more
    /// than "download".
    static func suggestionDownloadRowLabel(name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.chat.download.rowLabel",
            defaultValue: "Download \(name)",
            comment: "Accessibility label of the button that downloads one song from a suggestion row"
        )
    }
}

// MARK: - What a row's download currently says

extension LibraryChatStrings {
    static let statusResolving = LocalizedStringResource(
        "app.assistant.chat.status.resolving",
        defaultValue: "Looking up…",
        comment: "Status on a suggestion row while its video is being looked up"
    )

    static let statusNotFound = LocalizedStringResource(
        "app.assistant.chat.status.notFound",
        defaultValue: "Not found",
        comment: "Status on a suggestion row whose song no video could be found for"
    )

    static let statusAlreadyDownloaded = LocalizedStringResource(
        "app.assistant.chat.status.alreadyDownloaded",
        defaultValue: "Already downloaded",
        comment: "Advisory status on a suggestion row whose song is already in the download history"
    )

    static let statusQueued = LocalizedStringResource(
        "app.assistant.chat.status.queued",
        defaultValue: "Queued",
        comment: "Status on a suggestion row waiting in the download queue"
    )

    static let statusDownloading = LocalizedStringResource(
        "app.assistant.chat.status.downloading",
        defaultValue: "Downloading",
        comment: "Status on a suggestion row whose song is transferring; the percentage is drawn as a bar beside it"
    )

    static let statusConverting = LocalizedStringResource(
        "app.assistant.chat.status.converting",
        defaultValue: "Converting…",
        comment: "Status on a suggestion row whose downloaded file is being converted"
    )

    static let statusDownloaded = LocalizedStringResource(
        "app.assistant.chat.status.downloaded",
        defaultValue: "Downloaded",
        comment: "Status on a suggestion row whose song finished downloading"
    )

    static let statusFailed = LocalizedStringResource(
        "app.assistant.chat.status.failed",
        defaultValue: "Failed",
        comment: "Status on a suggestion row whose download, import or playlist append gave up"
    )

    /// The terminal success for a song the conversation named a playlist for.
    static func statusAddedToPlaylist(name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.assistant.chat.status.addedToPlaylist",
            defaultValue: "Added to “\(name)”",
            comment: "Status on a suggestion row whose song was added to the named playlist"
        )
    }

    /// The same fact when the playlist's name could not be read — the rendering side
    /// owns this fallback, exactly as ``ChatDownloadToastCoalescer/summaryText(count:playlist:)``
    /// does for the toast.
    static let statusAddedToUnnamedPlaylist = LocalizedStringResource(
        "app.assistant.chat.status.addedToUnnamedPlaylist",
        defaultValue: "Added to a playlist",
        comment: "Status on a suggestion row added to a playlist whose name could not be read"
    )
}
