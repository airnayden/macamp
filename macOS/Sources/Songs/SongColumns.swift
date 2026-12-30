// SongColumns — which columns the song list shows, and how wide each one is.
//
// The headings and every row read the same numbers, so they cannot drift apart, and the
// numbers are plain arithmetic, so they can be tested without a window.
import CoreGraphics
import Persistence

/// A column the listener can switch on and off. The title with the artist is always there.
enum SongColumn: String, CaseIterable, Identifiable {
    case album, genre, year, bpm, extras, plays, time

    static let standard: Set<SongColumn> = [.album, .extras, .plays, .time]

    var id: String {
        rawValue
    }

    /// What a click on its heading sorts by.
    var sortKey: SongOrder.Key? {
        switch self {
        case .album: .album
        case .genre: .genre
        case .year: .year
        case .bpm: .bpm
        case .extras: nil
        case .plays: .plays
        case .time: .duration
        }
    }
}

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

    /// The title, and the album where it is shown, together never get less than this: the
    /// other columns give way first, in this order.
    static let namesFrom: CGFloat = 263
    private static let givingWay: [SongColumn] = [.extras, .year, .genre, .bpm, .plays, .time]

    /// Left to right, those there is room for.
    let shown: [SongColumn]
    let titleWidth: CGFloat
    let albumWidth: CGFloat

    /// Where the title starts, for the heading above it.
    static var titleLeading: CGFloat {
        edge + checkWidth + coverSize + coverGap
    }

    init(width: CGFloat, choice: Set<SongColumn> = SongColumn.standard) {
        var left = choice
        for column in Self.givingWay where Self.free(width, left) < Self.namesFrom {
            left.remove(column)
        }
        shown = SongColumn.allCases.filter(left.contains)
        let free = max(0, Self.free(width, left))
        albumWidth = left.contains(.album) ? (free * 0.37).rounded(.down) : 0
        titleWidth = free - albumWidth
    }

    func width(of column: SongColumn) -> CGFloat {
        column == .album ? albumWidth : Self.fixedWidth(column)
    }

    /// What is left for the names beside the given columns.
    private static func free(_ width: CGFloat, _ columns: Set<SongColumn>) -> CGFloat {
        let taken = columns.reduce(0) { $0 + fixedWidth($1) + gap }
        return width - titleLeading - heartWidth - edge - gap - taken
    }

    private static func fixedWidth(_ column: SongColumn) -> CGFloat {
        switch column {
        case .album: 0
        case .genre: 112
        case .year, .bpm: 50
        case .extras: 68
        case .plays, .time: 58
        }
    }
}
