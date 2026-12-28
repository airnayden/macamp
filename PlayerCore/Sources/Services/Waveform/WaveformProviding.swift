// WaveformProviding — the fakeable seam for a song's loudness over time.
//
// One playable item in, a fixed number of `0...1` levels out: how loud the song is at
// each moment, relative to its own loudest part. It is what the hi-fi display draws.
//
// PlayerCore portability: Decoding + Foundation.
import Decoding
import Foundation

/// Supplies the loudness curve of a playable item.
public protocol WaveformProviding: Sendable {
    /// The remembered curve, or `nil` when this file has not been measured in its
    /// current form. Never decodes audio.
    func rememberedWaveform(for source: DecoderSource) async -> [Float]?

    /// Measures the curve by reading the file once, and remembers it.
    ///
    /// `nil` when the file cannot be read or the calling task was cancelled; neither is
    /// remembered, so a file that comes back is simply measured then.
    func measureWaveform(for source: DecoderSource) async -> [Float]?
}

/// Turns raw loudness readings into the levels a display draws.
public enum WaveformShape {
    /// Levels per song. More than the widest display has columns, so stretching the
    /// window never runs out of detail.
    public static let levelCount = 400

    /// Reduces any number of RMS readings to ``levelCount`` levels.
    ///
    /// Scaled to the song's own loud parts rather than to full scale, so a quiet old
    /// recording fills the display as well as a modern master. The 98th percentile is
    /// the reference instead of the maximum — one click must not flatten the rest. The
    /// exponent opens up the narrow range loud modern masters live in.
    public static func levels(fromRMS readings: [Float]) -> [Float] {
        guard !readings.isEmpty else { return [] }
        let clean = readings.map { $0.isFinite ? max(0, $0) : 0 }
        let reduced = (0 ..< levelCount).map { index in
            let lower = index * clean.count / levelCount
            let upper = max(lower + 1, (index + 1) * clean.count / levelCount)
            let slice = clean[lower ..< min(upper, clean.count)]
            let power = slice.reduce(Float(0)) { $0 + $1 * $1 } / Float(max(1, slice.count))
            return power.squareRoot()
        }
        let reference = reduced.sorted()[levelCount * 98 / 100]
        guard reference > silenceFloor else { return [Float](repeating: 0, count: levelCount) }
        return reduced.map { pow(min(1, $0 / reference), 1.5) }
    }

    /// −80 dBFS: below this a song is silence, not a very quiet recording.
    private static let silenceFloor: Float = 0.0001
}
