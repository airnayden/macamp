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

    /// Below this the marks give way to the names, and below the second one the plays do.
    static let extrasFrom: CGFloat = 640
    static let playsFrom: CGFloat = 580

    let titleWidth: CGFloat
    let albumWidth: CGFloat
    let extrasWidth: CGFloat
    let playsWidth: CGFloat
    let timeWidth: CGFloat

    var showsExtras: Bool {
        extrasWidth > 0
    }

    var showsPlays: Bool {
        playsWidth > 0
    }

    /// Where the title starts, for the heading above it.
    static var titleLeading: CGFloat {
        edge + checkWidth + coverSize + coverGap
    }

    init(width: CGFloat) {
        extrasWidth = width >= Self.extrasFrom ? 68 : 0
        playsWidth = width >= Self.playsFrom ? 58 : 0
        timeWidth = 58
        let columns: CGFloat = 3 + (extrasWidth > 0 ? 1 : 0) + (playsWidth > 0 ? 1 : 0)
        let fixed = Self.titleLeading + extrasWidth + playsWidth + timeWidth
            + Self.heartWidth + Self.edge + Self.gap * columns
        let free = max(0, width - fixed)
        albumWidth = (free * 0.37).rounded(.down)
        titleWidth = free - albumWidth
    }
}
