import Foundation

/// Copy about how often and when songs were played.
enum StatsPanelStrings {
    static let title = LocalizedStringResource(
        "app.panel.stats.title",
        defaultValue: "Your listening",
        comment: "Title of the page with listening statistics, and its name in the sidebar"
    )
    static let overview = LocalizedStringResource(
        "app.panel.stats.overview",
        defaultValue: "Overview",
        comment: "Section heading for overall play statistics"
    )
    static let topPlayed = LocalizedStringResource(
        "app.panel.stats.topPlayed",
        defaultValue: "Most Played",
        comment: "Section heading for the top played tracks list"
    )
    static func playCount(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.panel.stats.playCount",
            defaultValue: "Played ^[\(count) time](inflect: true)",
            comment: "Play count for the current track"
        )
    }

    static let refresh = LocalizedStringResource(
        "app.panel.stats.refresh",
        defaultValue: "Refresh",
        comment: "Tooltip for the refresh button on the stats panel"
    )
    static let refreshed = LocalizedStringResource(
        "app.panel.stats.refreshed",
        defaultValue: "Up to date",
        comment: "Toast shown after stats are refreshed"
    )
    static func listenedCount(_ count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.panel.stats.listenedCount",
            defaultValue: "Listened fully ^[\(count) time](inflect: true)",
            comment: "Number of times a track was listened to for more than 1 minute"
        )
    }

    static let lastPlayed = LocalizedStringResource(
        "app.panel.stats.lastPlayed",
        defaultValue: "Last played",
        comment: "Row label for when the current track was most recently played"
    )
    static let firstPlayed = LocalizedStringResource(
        "app.panel.stats.firstPlayed",
        defaultValue: "First played",
        comment: "Row label for when the current track was played for the first time"
    )
    static let timeListened = LocalizedStringResource(
        "app.panel.stats.timeListened",
        defaultValue: "Time listened",
        comment: "Row label for the total time spent listening to the current track"
    )
    static func skipCount(count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.panel.stats.skipCount",
            defaultValue: "Skipped ^[\(count) time](inflect: true)",
            comment: "How many plays of the current track the listener cut short"
        )
    }

    static let emptyTitle = LocalizedStringResource(
        "app.panel.stats.emptyTitle",
        defaultValue: "No Stats Yet",
        comment: "Empty-state title when there is nothing to show statistics for"
    )
    static let emptyMessage = LocalizedStringResource(
        "app.panel.stats.emptyMessage",
        defaultValue: "Play some music to start collecting statistics.",
        comment: "Empty-state message explaining how statistics get collected"
    )
}
