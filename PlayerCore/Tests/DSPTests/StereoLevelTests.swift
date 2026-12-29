@testable import DSP
import Foundation
import Testing

/// What the level needles read from the tap's rings.
@Suite("Stereo level")
struct StereoLevelTests {
    private func tone(_ amplitude: Float, count: Int = 4096) -> [Float] {
        (0 ..< count).map { amplitude * Float(sin(2 * Double.pi * 997 * Double($0) / 44100)) }
    }

    @Test("each channel reads its own loudness")
    func channels() {
        let provider = SpectrumProvider()
        provider.ingest(tone(1), count: 4096)
        provider.ingestChannel1(tone(0.1), count: 4096)
        let level = provider.latestLevel(channelCount: 2)
        // A sine's average is 3 dB under its peak.
        #expect(abs(level.left - -3.01) < 0.1)
        #expect(abs(level.right - -23.01) < 0.1)
    }

    @Test("a mono song shows on both needles, not the last stereo song's right side")
    func mono() {
        let provider = SpectrumProvider()
        provider.ingestChannel1(tone(1), count: 4096)
        provider.ingest(tone(0.1), count: 4096)
        let level = provider.latestLevel(channelCount: 1)
        #expect(level.right == level.left)
        #expect(abs(level.left - -23.01) < 0.1)
    }

    @Test("silence, and a player that has not started, rest the needles")
    func silence() {
        let provider = SpectrumProvider()
        #expect(provider.latestLevel(channelCount: 2) == .silence)
        provider.ingest([Float](repeating: 0, count: 4096), count: 4096)
        #expect(provider.latestLevel(channelCount: 2) == .silence)
    }
}
