import Foundation

/// How much a list holds, in words.
enum SongCountStrings {
    static func songs(_ count: Int) -> String {
        inflected(LocalizedStringResource(
            "ios.songs.count",
            defaultValue: "^[\(count) song](inflect: true)",
            comment: "How many songs a list holds"
        ))
    }

    static func albums(_ count: Int) -> String {
        inflected(LocalizedStringResource(
            "ios.albums.count",
            defaultValue: "^[\(count) album](inflect: true)",
            comment: "How many albums an artist has"
        ))
    }

    /// `26 songs, 1 hour, 42 minutes`: what a list holds and how long it plays.
    static func summary(count: Int, seconds: Double) -> String {
        joined(count, seconds, width: .wide)
    }

    /// `26 songs, 1 hr, 42 min`, for where there is little room.
    static func short(count: Int, seconds: Double) -> String {
        joined(count, seconds, width: .abbreviated)
    }

    private static func joined(
        _ count: Int,
        _ seconds: Double,
        width: Duration.UnitsFormatStyle.UnitWidth
    ) -> String {
        let songs = songs(count)
        guard seconds.isFinite, seconds >= 60 else { return songs }
        // The two largest units that say something.
        let time = Duration.seconds(seconds).formatted(
            .units(allowed: [.days, .hours, .minutes], width: width, maximumUnitCount: 2)
        )
        return String(localized: LocalizedStringResource(
            "ios.songs.summary",
            defaultValue: "\(songs), \(time)",
            comment: "First how many songs a list holds, then how long they play together, e.g. '26 songs, 1 hour, 42 minutes'"
        ))
    }

    private static func inflected(_ resource: LocalizedStringResource) -> String {
        String(AttributedString(localized: resource).inflected().characters)
    }
}
