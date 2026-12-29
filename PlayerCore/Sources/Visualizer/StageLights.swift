// StageLights — the MacAMP street at night, moving with the music.
//
// Turns one analysed frame of sound into how brightly each light of the picture burns:
// the neon and the sun follow the bass, the car's tail lights follow it a little harder,
// and the nine towers of the skyline are an equalizer, low notes on the left. Pure
// arithmetic with the elapsed time passed in, so it is tested without a screen.
//
// Large parts of the window change brightness here, so the lights rise and fall slowly
// enough that they swell rather than flash, whatever is playing.
import Foundation

public struct StageLights: Sendable, Equatable {
    public static let towerCount = 9

    /// The bolt, the sun and the sign, `0...1`.
    public private(set) var glow = 0.0
    /// The car's tail lights, `0...1`.
    public private(set) var tail = 0.0
    /// How high each tower is lit, `0...1`, low notes first.
    public private(set) var towers = [Double](repeating: 0, count: StageLights.towerCount)

    private var usualBass = 0.0
    private var hasHeard = false

    public init() {}

    /// What the street looks like when it does not move: the lights are on, evenly.
    public static let steady: StageLights = {
        var lights = StageLights()
        lights.glow = 0.45
        lights.tail = 0.45
        lights.towers = [0.62, 0.8, 0.5, 0.74, 0.42, 0.56, 0.36, 0.5, 0.32]
        return lights
    }()

    /// Whether everything has gone dark, so nobody has to redraw it.
    public var isOut: Bool {
        max(glow, tail, towers.max() ?? 0) < 0.004
    }

    /// Seconds in which a light gets most of the way up, and most of the way down.
    static let rise = 0.09
    static let fall = 0.5
    /// Seconds over which "usual" bass is averaged. A beat is what stands out from it.
    private static let memory = 2.5

    /// Moves the lights on by `elapsed` seconds towards what `spectrum` calls for.
    ///
    /// An empty spectrum means silence, and the lights go down.
    ///
    /// - Parameter spectrum: `0...1` per band, bands spaced evenly by pitch.
    public mutating func step(spectrum: [Float], elapsed: Double) {
        guard elapsed.isFinite, elapsed > 0 else { return }
        let bass = Self.average(spectrum, 0.18 ..< 0.36)
        if !hasHeard {
            usualBass = bass
            hasHeard = !spectrum.isEmpty
        }
        usualBass += (bass - usualBass) * Self.share(elapsed, Self.memory)

        let loudness = Self.unit((bass - 0.35) / 0.5)
        let beat = Self.unit((bass - usualBass) * 7)
        glow = Self.move(glow, to: loudness * 0.55 + beat * 0.45, elapsed)
        tail = Self.move(tail, to: loudness * 0.4 + beat * 0.6, elapsed)

        let lowest = 0.18
        let width = (0.92 - lowest) / Double(Self.towerCount)
        for index in towers.indices {
            let start = lowest + Double(index) * width
            let level = Self.average(spectrum, start ..< start + width)
            // High notes are always quieter; without this the right side would stay dark.
            let lifted = level + Double(index) * 0.018
            towers[index] = Self.move(towers[index], to: Self.unit((lifted - 0.3) / 0.5), elapsed)
        }
    }

    private static func move(_ value: Double, to target: Double, _ elapsed: Double) -> Double {
        value + (target - value) * share(elapsed, target > value ? rise : fall)
    }

    private static func share(_ elapsed: Double, _ time: Double) -> Double {
        1 - exp(-min(elapsed, 1) / time)
    }

    private static func unit(_ value: Double) -> Double {
        min(1, max(0, value))
    }

    /// The mean level of a slice of the bands, given as a share of all of them.
    private static func average(_ spectrum: [Float], _ part: Range<Double>) -> Double {
        guard !spectrum.isEmpty else { return 0 }
        let count = Double(spectrum.count)
        let first = min(spectrum.count - 1, Int(part.lowerBound * count))
        let last = min(spectrum.count, max(first + 1, Int(part.upperBound * count)))
        return spectrum[first ..< last].reduce(0.0) { $0 + Double($1) } / Double(last - first)
    }
}
