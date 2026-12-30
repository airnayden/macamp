// Lyrics sidebar + browser copy, kept out of
// `MacAMPStrings.swift` so that file stays within the SwiftLint
// type-body-length / file-length budgets. These remain `MacAMPStrings` members
// (referenced as `MacAMPStrings.sidebarLyrics` etc.) via this extension.
import Foundation

extension MacAMPStrings {
    static let sidebarLyrics = LocalizedStringResource(
        "app.sidebar.lyrics",
        defaultValue: "Lyrics",
        comment: "Sidebar item listing every track whose lyrics are already cached"
    )
    static let lyricsBrowserEmptyTitle = LocalizedStringResource(
        "app.lyrics.browser.emptyTitle",
        defaultValue: "No lyrics yet",
        comment: "Empty-state title on the Lyrics browser before any lyrics are cached"
    )
    static let lyricsBrowserEmptyMessage = LocalizedStringResource(
        "app.lyrics.browser.emptyMessage",
        defaultValue: """
        MacAMP takes them from your music files and from .lrc files beside them. To look up the rest online, \
        use “Fill in missing details” in Settings ▸ Library.
        """,
        comment: "Empty-state message on the Lyrics browser explaining how lyrics get cached"
    )
    static let lyricsBrowserFindLine = LocalizedStringResource(
        "app.lyrics.browser.findLine",
        defaultValue: "Find a line",
        comment: "Button above the songs with lyrics: opens the search, which also looks through the words of the songs"
    )
    static let lyricsBrowserSyncedBadge = LocalizedStringResource(
        "app.lyrics.browser.syncedBadge",
        defaultValue: "Synced lyrics",
        comment: "Accessibility label for the badge marking a track whose cached lyrics are time-synced"
    )
}
