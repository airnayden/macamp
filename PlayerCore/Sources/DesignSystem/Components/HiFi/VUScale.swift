import Foundation

/// The dial of a level meter: which angle a loudness has on it, and how its needle moves.
public enum VUScale {
    public struct Mark: Sendable, Equatable {
        /// Loudness in volume units, as printed on the dial.
        public let value: Double
        /// Degrees from straight up, to the right.
        public let angle: Double

        public var label: String {
            let digits = String(Int(abs(value)))
            if value == 0 { return digits }
            return (value < 0 ? "-" : "+") + digits
        }
    }

    /// The printed marks, from the left. The dial is not even: the loud end gets the room.
    public static let marks = [
        Mark(value: -20, angle: -44),
        Mark(value: -10, angle: -26),
        Mark(value: -7, angle: -12),
        Mark(value: -5, angle: 2),
        Mark(value: -3, angle: 14),
        Mark(value: 0, angle: 26),
        Mark(value: 3, angle: 44),
    ]

    /// From here on the dial is red.
    public static let redAngle = 26.0
    /// Where the needle lies with nothing playing, a little below the lowest mark.
    public static let restAngle = -47.0
    /// Where it stops at the loud end.
    public static let stopAngle = 47.0

    /// The digital level that stands on 0. Chosen so a loud modern record swings around
    /// the start of the red and a quiet old one still moves in the middle of the dial.
    public static let zeroLevel = -10.0

    /// - Parameter level: average loudness in dBFS.
    public static func angle(forLevel level: Double) -> Double {
        guard level.isFinite else { return restAngle }
        let value = level - zeroLevel
        guard let first = marks.first, let last = marks.last else { return restAngle }
        if value <= first.value {
            // Fades out below the last mark instead of dropping off it.
            let below = min(1, (first.value - value) / 20)
            return first.angle + (restAngle - first.angle) * below
        }
        if value >= last.value { return min(stopAngle, last.angle + (value - last.value)) }
        for (lower, upper) in zip(marks, marks.dropFirst()) where value <= upper.value {
            let share = (value - lower.value) / (upper.value - lower.value)
            return lower.angle + (upper.angle - lower.angle) * share
        }
        return last.angle
    }
}

/// A needle with some weight: it takes about a third of a second to follow the music and
/// swings the slightest bit past, like the real thing.
public struct VUNeedle: Sendable, Equatable {
    public private(set) var angle = VUScale.restAngle
    private var speed = 0.0

    private static let stiffness = 17.0
    private static let damping = 0.81
    private static let step = 1.0 / 240

    public init() {}

    /// Whether it lies still on its pin, so nobody has to redraw it.
    public var isAtRest: Bool {
        abs(angle - VUScale.restAngle) < 0.05 && abs(speed) < 0.5
    }

    public mutating func follow(_ target: Double, elapsed: Double) {
        guard elapsed.isFinite, elapsed > 0 else { return }
        var left = min(elapsed, 0.25)
        while left > 0 {
            let step = min(left, Self.step)
            let pull = Self.stiffness * Self.stiffness * (target - angle)
            speed += (pull - 2 * Self.damping * Self.stiffness * speed) * step
            angle = min(VUScale.stopAngle, max(VUScale.restAngle, angle + speed * step))
            left -= step
        }
    }
}
