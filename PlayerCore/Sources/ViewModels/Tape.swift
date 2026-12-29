// Tape — a list of songs as the two sides of a cassette.
//
// The deck shows a playlist or an album as a tape: the first half of the playing time is
// side A, the rest is side B, and no song is cut in two. Everything the deck says (how
// much of the side is left, how full each reel is, what turning over plays) comes from
// here, so it is true to the real list and testable without a screen.
import Foundation

public struct Tape: Sendable, Equatable {
    public enum Side: String, Sendable, Equatable { case front, back }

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

    /// Start time of every song, plus the end of the last one.
    private let starts: [Double]
    /// Index of the first song on the back, or the number of songs when there is none.
    public let turnIndex: Int

    /// - Parameter lengths: seconds per song in list order, `nil` where unknown.
    public init(lengths: [Double?]) {
        let known = lengths.compactMap(\.self).filter { $0 > 0 }
        let usual = known.isEmpty ? Self.unknownLength : known.reduce(0, +) / Double(known.count)
        var starts = [0.0]
        starts.reserveCapacity(lengths.count + 1)
        for length in lengths {
            let seconds = length.flatMap { $0 > 0 ? $0 : nil } ?? usual
            starts.append((starts.last ?? 0) + seconds)
        }
        self.starts = starts
        turnIndex = Self.turn(starts)
    }

    public var songCount: Int {
        starts.count - 1
    }

    public var hasBack: Bool {
        turnIndex < songCount
    }

    public func side(ofSong index: Int) -> Side {
        index < turnIndex ? .front : .back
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
        let end = side == .front ? starts[turnIndex] : starts[songCount]
        let length = starts[index + 1] - starts[index]
        let now = starts[index] + min(length, max(0, elapsed))
        return Position(side: side, played: now - begin, left: end - now)
    }

    /// The split between two songs that comes closest to half of the playing time.
    private static func turn(_ starts: [Double]) -> Int {
        let count = starts.count - 1
        guard count > 1, let whole = starts.last else { return max(0, count) }
        let half = whole / 2
        return (1 ..< count).min { abs(starts[$0] - half) < abs(starts[$1] - half) } ?? count
    }
}
