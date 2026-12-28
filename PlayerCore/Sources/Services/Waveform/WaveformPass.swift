// WaveformPass — one file, one read, one loudness curve.
//
// Reads the item in small windows through its OWN decoder and keeps one number per
// window, so memory stays flat and the live engine is never touched. A very long file
// (a mix, a whole concert) is sampled instead of read end to end: a short stretch at
// each of the points the display can show, which costs the same for one hour as for ten.
//
// PlayerCore portability: Accelerate + AVFAudio + Decoding + Foundation.
import Accelerate
import AVFAudio
import Decoding
import Foundation

struct WaveformPass {
    let decoderProvider: any DecoderProviding

    /// Frames per loudness reading.
    static let windowFrames = 2048
    /// Items longer than this are sampled rather than read whole.
    static let longestFullRead: Double = 20 * 60
    /// Windows read at each point of a sampled item (about 0.4 s at 44.1 kHz).
    static let windowsPerSample = 8

    /// - Throws: a decoder error, or `CancellationError` — checked before every window.
    func run(_ source: DecoderSource) async throws -> [Float] {
        // Through the shared gate, like every other offline open: see ``DecoderOpenGate``.
        let decoder = try await DecoderOpenGate.shared.open(source.url, with: decoderProvider)
        let start = source.frameRange?.lowerBound ?? 0
        let fileEnd = decoder.frameLength > 0 ? decoder.frameLength : AVAudioFramePosition.max
        let end = min(source.frameRange?.upperBound ?? fileEnd, fileEnd)
        guard end > start else { return [] }
        if start > 0 { try decoder.seek(toFrame: start) }

        let stream = try MonoSampleStream(
            decoder: decoder,
            url: source.url,
            capacity: AVAudioFrameCount(Self.windowFrames)
        )
        let isLong = end != AVAudioFramePosition.max
            && Double(end - start) / stream.sampleRate > Self.longestFullRead
        let readings = isLong && decoder.supportsSeeking
            ? try sampled(stream, decoder: decoder, from: start, to: end)
            : try readWhole(stream, frames: end - start)
        return WaveformShape.levels(fromRMS: readings)
    }

    private func readWhole(_ stream: MonoSampleStream, frames: AVAudioFramePosition) throws -> [Float] {
        var window = [Float](repeating: 0, count: Self.windowFrames)
        var readings: [Float] = []
        var remaining = frames
        while remaining > 0 {
            try Task.checkCancellation()
            let produced = try stream.readMono(into: &window)
            if produced == 0 { break }
            let wanted = Int(min(remaining, AVAudioFramePosition(produced)))
            readings.append(Self.rms(window, count: wanted))
            remaining -= AVAudioFramePosition(wanted)
        }
        return readings
    }

    private func sampled(
        _ stream: MonoSampleStream,
        decoder: any PCMDecoding,
        from start: AVAudioFramePosition,
        to end: AVAudioFramePosition
    ) throws -> [Float] {
        var window = [Float](repeating: 0, count: Self.windowFrames)
        let points = WaveformShape.levelCount
        return try (0 ..< points).map { point in
            try Task.checkCancellation()
            try decoder
                .seek(toFrame: start + (end - start) * AVAudioFramePosition(point) / AVAudioFramePosition(points))
            var power: Float = 0
            var count = 0
            for _ in 0 ..< Self.windowsPerSample {
                let produced = try stream.readMono(into: &window)
                if produced == 0 { break }
                let reading = Self.rms(window, count: produced)
                power += reading * reading
                count += 1
            }
            return count > 0 ? (power / Float(count)).squareRoot() : 0
        }
    }

    private static func rms(_ samples: [Float], count: Int) -> Float {
        guard count > 0 else { return 0 }
        var result: Float = 0
        vDSP_rmsqv(samples, 1, &result, vDSP_Length(count))
        return result
    }
}
