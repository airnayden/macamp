// Tape — a list of songs as a cassette.
//
// On a cassette of a given length each side takes as many songs as fit on it, and what fits
// on neither is left over. A playlist without one lies on a single side as long as itself,
// and an album is turned over at half time. No song is ever cut in two. Everything the deck
// says (how much of the side is left, how full each reel is, what turning over plays) comes
// from here, so it is true to the real list and testable without a screen.
import Foundation

public struct Tape: Sendable, Equatable {
    public enum Side: String, Sendable, Equatable { case front, back }

    /// What the songs are put on.
    public enum Cassette: Sendable, Equatable {
        /// One side as long as the songs.
        case oneSide
        /// Two sides as long as the songs, turned over where half of the time is closest.
        case halves
        /// Two sides of so many seconds each.
        case sides(seconds: Double)
    }

    /// Where the head stands.
    public struct Position: Sendable, Equatable {
        public let side: Side
        /// Seconds of this side already past, and still to come.
        public let played: Double
        public let left: Double

        /// How much of the side is past, `0...1`.
        public var share: Double {
            let whole = played + left
            return whole > 0 ? min(1, max(0, played / whole)) : 0
        }
    }

    /// Stands in for a song whose length nobody has measured yet.
    static let unknownLength = 210.0

    public let cassette: Cassette
    /// Start time of every song, plus the end of the last one.
    private let starts: [Double]
    /// Index of the first song on the back, or the number of songs when there is none.
    public let turnIndex: Int
    /// Index of the first song that is on neither side, or the number of songs when all fit.
    public let endIndex: Int

    /// - Parameters:
    ///   - lengths: seconds per song in list order, `nil` where unknown.
    ///   - cassette: what they are put on.
    public init(lengths: [Double?], on cassette: Cassette = .oneSide) {
        let known = lengths.compactMap(\.self).filter { $0 > 0 }
        let usual = known.isEmpty ? Self.unknownLength : known.reduce(0, +) / Double(known.count)
        var starts = [0.0]
        starts.reserveCapacity(lengths.count + 1)
        for length in lengths {
            let seconds = length.flatMap { $0 > 0 ? $0 : nil } ?? usual
            starts.append((starts.last ?? 0) + seconds)
        }
        self.cassette = cassette
        self.starts = starts
        switch cassette {
        case .oneSide:
            turnIndex = lengths.count
            endIndex = lengths.count
        case .halves:
            turnIndex = Self.turn(starts)
            endIndex = lengths.count
        case let .sides(room):
            turnIndex = Self.fill(starts, from: 0, room: room)
            endIndex = Self.fill(starts, from: turnIndex, room: room)
        }
    }

    /// Seconds of music on one side.
    public func length(of side: Side) -> Double {
        side == .front ? starts[turnIndex] : starts[endIndex] - starts[turnIndex]
    }

    /// Seconds of music that is on neither side.
    public var leftOver: Double {
        (starts.last ?? 0) - starts[endIndex]
    }

    public var songCount: Int {
        starts.count - 1
    }

    /// Whether anything is on the other side.
    public var hasBack: Bool {
        turnIndex < songCount
    }

    /// A tape with nothing on its back, or nothing at all, lies with its front up.
    public func side(ofSong index: Int) -> Side {
        hasBack && index >= turnIndex ? .back : .front
    }

    /// The song that plays when the tape is turned over from `side`.
    public func firstSong(afterTurningFrom side: Side) -> Int? {
        guard hasBack else { return nil }
        return side == .front ? turnIndex : 0
    }

    /// `nil` when the tape has no such song.
    public func position(song index: Int, elapsed: Double) -> Position? {
        guard index >= 0, index < songCount else { return nil }
        let side = side(ofSong: index)
        let begin = side == .front ? 0 : starts[turnIndex]
        // Past the end of the cassette, as after a shuffle, the back goes on to the last song.
        let end = side == .front ? starts[turnIndex] : starts[index < endIndex ? endIndex : songCount]
        let length = starts[index + 1] - starts[index]
        let now = starts[index] + min(length, max(0, elapsed))
        return Position(side: side, played: now - begin, left: end - now)
    }

    /// The first song that no longer fits on a side that starts with `first`. A song longer
    /// than a whole side still gets one to itself: a tape with nothing on it plays nothing.
    private static func fill(_ starts: [Double], from first: Int, room: Double) -> Int {
        let count = starts.count - 1
        guard first < count else { return count }
        var end = first + 1
        while end < count, starts[end + 1] - starts[first] <= room {
            end += 1
        }
        return end
    }

    /// The split between two songs that comes closest to half of the playing time.
    private static func turn(_ starts: [Double]) -> Int {
        let count = starts.count - 1
        guard count > 1, let whole = starts.last else { return max(0, count) }
        let half = whole / 2
        return (1 ..< count).min { abs(starts[$0] - half) < abs(starts[$1] - half) } ?? count
    }
}
