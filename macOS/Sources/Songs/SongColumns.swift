// SongColumns — how wide each column of the song list is.
//
// The headings and every row read the same numbers, so they cannot drift apart, and the
// numbers are plain arithmetic, so they can be tested without a window.
import CoreGraphics

struct SongColumns: Equatable {
    static let rowHeight: CGFloat = 50
    static let headingHeight: CGFloat = 32
    static let coverSize: CGFloat = 36

    /// The checkbox and the cover, up to where the title starts.
    static let checkWidth: CGFloat = 27
    static let coverGap: CGFloat = 12
    static let gap: CGFloat = 14
    static let edge: CGFloat = 10
    static let heartWidth: CGFloat = 28

    /// Below this the list keeps only what a song is called and how long it is.
    static let detailsFrom: CGFloat = 640

    let titleWidth: CGFloat
    let albumWidth: CGFloat
    let extrasWidth: CGFloat
    let playsWidth: CGFloat
    let timeWidth: CGFloat

    var showsDetails: Bool {
        extrasWidth > 0
    }

    /// Where the title starts, for the heading above it.
    static var titleLeading: CGFloat {
        edge + checkWidth + coverSize + coverGap
    }

    init(width: CGFloat) {
        let details = width >= Self.detailsFrom
        extrasWidth = details ? 68 : 0
        playsWidth = details ? 58 : 0
        timeWidth = 58
        let columns: CGFloat = details ? 5 : 3
        let fixed = Self.titleLeading + extrasWidth + playsWidth + timeWidth
            + Self.heartWidth + Self.edge + Self.gap * columns
        let free = max(0, width - fixed)
        albumWidth = (free * 0.37).rounded(.down)
        titleWidth = free - albumWidth
    }
}
