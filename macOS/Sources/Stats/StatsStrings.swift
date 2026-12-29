// StatsStrings — the words of "Your listening".
//
// They are careful to say which figures follow the chosen period and which do not: see
// `rawHorizonCaption` and `lifetimeCaption`, without which the page would mislead.
import Foundation
import Services

enum StatsStrings {
    // MARK: The period

    static let windowFilterLabel = LocalizedStringResource(
        "app.stats.windowFilter.label",
        defaultValue: "Period",
        comment: "Accessibility label for the control that picks which time span the statistics cover"
    )
    static let windowFilterHelp = LocalizedStringResource(
        "app.stats.windowFilter.help",
        defaultValue: "Choose the time span these statistics cover",
        comment: "Tooltip for the control that picks which time span the statistics cover"
    )
    static let windowLast7Days = LocalizedStringResource(
        "app.stats.window.last7Days",
        defaultValue: "7 days",
        comment: "Statistics period covering the last seven days"
    )
    static let windowLast30Days = LocalizedStringResource(
        "app.stats.window.last30Days",
        defaultValue: "30 days",
        comment: "Statistics period covering the last thirty days"
    )
    static let windowLast12Months = LocalizedStringResource(
        "app.stats.window.last12Months",
        defaultValue: "12 months",
        comment: "Statistics period covering the last twelve months"
    )
    static let windowAllTime = LocalizedStringResource(
        "app.stats.window.allTime",
        defaultValue: "All time",
        comment: "Statistics period covering the whole retained history"
    )

    static func windowName(_ kind: ListeningWindowKind) -> LocalizedStringResource {
        switch kind {
        case .last7Days: windowLast7Days
        case .last30Days: windowLast30Days
        case .last12Months: windowLast12Months
        case .allTime: windowAllTime
        }
    }

    // MARK: The panel

    static let cardPlays = LocalizedStringResource(
        "app.stats.card.plays",
        defaultValue: "Plays",
        comment: "Overview card label: how many tracks were played in the selected period"
    )
    static let cardListeningTime = LocalizedStringResource(
        "app.stats.card.listeningTime",
        defaultValue: "Time listened",
        comment: "Overview card label: how long the listener actually heard music in the selected period"
    )
    static let cardCompletion = LocalizedStringResource(
        "app.stats.card.completion",
        defaultValue: "Heard to the end",
        comment: "Overview card label: what share of plays reached the end of the track"
    )
    static let cardSkipRate = LocalizedStringResource(
        "app.stats.card.skipRate",
        defaultValue: "Skipped",
        comment: "Overview card label: what share of plays the listener cut short"
    )
    static let nothingPlayed = LocalizedStringResource(
        "app.stats.top.empty",
        defaultValue: "Nothing played in this period yet.",
        comment: "Shown in place of figures or a list when the selected period has no plays"
    )

    /// Says when in the day the listener plays the most.
    static func mostIn(_ daypart: ListeningDaypart) -> LocalizedStringResource {
        switch daypart {
        case .night: mostAtNight
        case .morning: mostInTheMorning
        case .afternoon: mostInTheAfternoon
        case .evening: mostInTheEvening
        }
    }

    private static let mostAtNight = LocalizedStringResource(
        "app.stats.mostIn.night",
        defaultValue: "You listen most at night",
        comment: "Heading of the listening page when most plays fall between midnight and 6 a.m."
    )
    private static let mostInTheMorning = LocalizedStringResource(
        "app.stats.mostIn.morning",
        defaultValue: "You listen most in the morning",
        comment: "Heading of the listening page when most plays fall between 6 a.m. and noon"
    )
    private static let mostInTheAfternoon = LocalizedStringResource(
        "app.stats.mostIn.afternoon",
        defaultValue: "You listen most in the afternoon",
        comment: "Heading of the listening page when most plays fall between noon and 6 p.m."
    )
    private static let mostInTheEvening = LocalizedStringResource(
        "app.stats.mostIn.evening",
        defaultValue: "You listen most in the evening",
        comment: "Heading of the listening page when most plays fall between 6 p.m. and midnight"
    )

    /// - Parameter month: written out, `December 2024`.
    static func rawHorizonCaption(month: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.stats.caption.rawHorizon",
            defaultValue: """
            Per-track and time-of-day detail covers plays since \(month); \
            artist and genre totals are all-time.
            """,
            comment: "Explains that some all-time figures only reach back to the month detailed history begins"
        )
    }

    // MARK: What VoiceOver says of the charts

    static let clockHourTitle = LocalizedStringResource(
        "app.stats.clock.hourTitle",
        defaultValue: "By hour of day",
        comment: "Title of the chart showing how many tracks were played in each hour of the day"
    )
    static let clockWeekdayTitle = LocalizedStringResource(
        "app.stats.clock.weekdayTitle",
        defaultValue: "By day of week",
        comment: "Title of the chart showing how many tracks were played on each day of the week"
    )

    static func clockHourPeak(hour: Int, plays: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.stats.clock.hourTitle.peak",
            defaultValue: "Plays by hour of day. Busiest hour \(hour), \(plays) plays.",
            comment: "VoiceOver summary of the hour-of-day chart, naming its busiest hour"
        )
    }

    static func clockWeekdayPeak(day: String, plays: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.stats.clock.weekdayTitle.peak",
            defaultValue: "Plays by day of week. Busiest day \(day), \(plays) plays.",
            comment: "VoiceOver summary of the day-of-week chart, naming its busiest day"
        )
    }
}

// MARK: - Lists

extension StatsStrings {
    static let mostPlayedSongs = LocalizedStringResource(
        "app.stats.mostPlayed.songs",
        defaultValue: "Most played songs",
        comment: "Heading of the list of most played songs in the selected period"
    )
    static let topArtists = LocalizedStringResource(
        "app.stats.top.artists",
        defaultValue: "Most played artists",
        comment: "Heading of the list of most played artists in the selected period"
    )
    static let topGenres = LocalizedStringResource(
        "app.stats.top.genres",
        defaultValue: "Most played genres",
        comment: "Heading of the list of most played genres in the selected period"
    )
    static let columnSong = LocalizedStringResource(
        "app.stats.column.song",
        defaultValue: "Song",
        comment: "Heading of the column with the names of songs"
    )
    static let columnReplayed = LocalizedStringResource(
        "app.stats.column.replayed",
        defaultValue: "Parts you replay",
        comment: "Heading of the column with a curve that shows which parts of a song are replayed"
    )
    static let columnTime = LocalizedStringResource(
        "app.stats.column.time",
        defaultValue: "Time",
        comment: "Heading of the column that says how long a song was listened to in all"
    )
    static let noSongDetail = LocalizedStringResource(
        "app.stats.noSongDetail",
        defaultValue: "There are no single songs on record for this period.",
        comment: "Shown in place of the most played songs when only monthly sums of the period were kept"
    )
    static let leftLibrary = LocalizedStringResource(
        "app.stats.leftLibrary",
        defaultValue: "No longer in the library",
        comment: "Tooltip on a song of the listening history whose file has left the library"
    )
    static let unknown = LocalizedStringResource(
        "app.stats.unknown",
        defaultValue: "Unknown",
        comment: "Placeholder for a track, artist or genre whose name was never recorded"
    )

    // MARK: The history

    static let historyGroupTitle = LocalizedStringResource(
        "app.stats.group.history",
        defaultValue: "All time",
        comment: "Heading of the page group whose figures ignore the selected period"
    )
    static let recentPlays = LocalizedStringResource(
        "app.stats.section.recentPlays",
        defaultValue: "Recently played",
        comment: "Section heading for the newest entries of the play history"
    )
    static let mostReplayed = LocalizedStringResource(
        "app.stats.section.mostReplayed",
        defaultValue: "Most replayed",
        comment: "Section heading for the tracks whose parts are replayed most often"
    )
    static let lifetimeMostPlayed = LocalizedStringResource(
        "app.stats.section.lifetimeMostPlayed",
        defaultValue: "Most played",
        comment: "Section heading for the all-time most played tracks, counted by the library's own play counters"
    )
    static let recentCaption = LocalizedStringResource(
        "app.stats.caption.recent",
        defaultValue: "Latest 50 plays.",
        comment: "Explains how many entries the recent-plays list shows"
    )
    static let replayedCaption = LocalizedStringResource(
        "app.stats.caption.replayed",
        defaultValue: "All time — songs need three full listens, or one passage heard three times.",
        comment: "Explains the noise floor and the lifetime scope of the most-replayed list"
    )
    static let lifetimeCaption = LocalizedStringResource(
        "app.stats.caption.lifetime",
        defaultValue: "All-time counts from your library's play counters — includes plays before detailed history began.",
        comment: "Explains that the lifetime most-played list comes from counters, not from the detailed history"
    )

    /// A row can say "1 full listen": one sitting that replayed a passage is enough for the
    /// list (`ReplayHeatAnalysis.hasTrustworthyShape`).
    static func passes(count: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.stats.replayed.passes",
            defaultValue: "^[\(count) full listen](inflect: true)",
            comment: "How many complete listens a most-replayed row's heatmap was built from"
        )
    }

    /// Names the bare percentage at the end of a row.
    static let replayAffinity = LocalizedStringResource(
        "app.stats.replayed.affinity",
        defaultValue: "Replay affinity",
        comment: "Label for the percentage measuring how concentrated a track's replays are"
    )
    static let skippedBadge = LocalizedStringResource(
        "app.stats.recent.skipped",
        defaultValue: "Skipped",
        comment: "Label for the marker on a recent-plays row whose track was cut short"
    )
}

/// The words around the written insights. The insights themselves arrive finished.
enum StatsInsightsStrings {
    static let refresh = LocalizedStringResource(
        "app.stats.insights.refresh",
        defaultValue: "Rewrite insights for this period",
        comment: "Tooltip and accessibility label for the button that regenerates the listening insights text"
    )
    static let generating = LocalizedStringResource(
        "app.stats.insights.generating",
        defaultValue: "Writing your insights…",
        comment: "Placeholder shown while the listening insights text is being generated"
    )
    static let empty = LocalizedStringResource(
        "app.stats.insights.empty",
        defaultValue: "No insights for this period yet.",
        comment: "Placeholder shown when there is nothing to say about the selected statistics period"
    )
}
