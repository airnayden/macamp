// LibraryTrackRow — a ``TrackRecord`` as the lists of songs show it: what they sort by, and
// its length as text.
import Persistence

/// One song of a list.
struct LibraryTrackRow: Identifiable {
    let track: TrackRecord

    var id: Int64 {
        track.id ?? 0
    }

    var titleText: String {
        track.displayTitle
    }

    var trackNumber: Int {
        track.trackNumber ?? 0
    }

    var durationSeconds: Double {
        track.duration ?? 0
    }

    var durationText: String {
        Self.format(durationSeconds)
    }

    static func format(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
