@testable import AudioEngine
import AVFAudio
import Foundation
import Testing

/// macOS hands a tap 100 ms at a time, whatever size was asked for. From 176.4 kHz up that is
/// more than one channel's ring holds, and up to 1.2.1 the first such block ended the app.
@Suite(.serialized)
struct HighSampleRateTapTests {
    /// The rates of high-resolution files, and 352.8 kHz, which DSD64 plays at.
    private static let rates: [Double] = [96000, 176_400, 192_000, 352_800, 384_000]

    @Test("100 ms at any rate leaves the newest samples in both rings", arguments: rates)
    func aBlockOfAnyLengthKeepsItsEnd(rate: Double) throws {
        let provider = SpectrumProvider()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2))
        let frames = Int(rate / 10)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
        buffer.frameLength = AVAudioFrameCount(frames)
        let channels = try #require(buffer.floatChannelData)
        for frame in 0 ..< frames {
            channels[0][frame] = Float(frame)
            channels[1][frame] = -Float(frame)
        }

        SFBPlaybackEngine.ingest(buffer, into: provider)
        SFBPlaybackEngine.ingest(buffer, into: provider)

        let newest = (frames - 4096 ..< frames).map { Float($0) }
        #expect(Self.latest(4096, channel: 0, of: provider) == newest)
        #expect(Self.latest(4096, channel: 1, of: provider) == newest.map { -$0 })
    }

    private static func latest(_ count: Int, channel: Int, of provider: SpectrumProvider) -> [Float] {
        var samples = [Float](repeating: .nan, count: count)
        samples.withUnsafeMutableBufferPointer { provider.latestWindow(channel: channel, into: $0, count: count) }
        return samples
    }

    /// The same through the real player, without a sound. Opt-in like ``TapLivenessDiagnostic``:
    ///   MACAMP_AUDIO_HW=1 swift test --filter HighSampleRateTapTests
    @MainActor
    @Test(
        "a high-resolution song plays on and moves the spectrum",
        .enabled(if: ProcessInfo.processInfo.environment["MACAMP_AUDIO_HW"] == "1"),
        arguments: [44100] + rates
    )
    func playsThroughTheRealPlayer(rate: Double) async throws {
        let url = try Self.makeTone(rate: rate)
        defer { try? FileManager.default.removeItem(at: url) }
        try await Self.expectToPlay(url)
    }

    @MainActor
    @Test(
        "a DSD64 song plays on and moves the spectrum",
        .enabled(if: ProcessInfo.processInfo.environment["MACAMP_AUDIO_HW"] == "1")
    )
    func playsDSD() async throws {
        try await Self.expectToPlay(AudioEngineFixtures.dsf)
    }

    @MainActor
    @Test(
        "a playlist goes from a normal song to a 192 kHz one and back",
        .enabled(if: ProcessInfo.processInfo.environment["MACAMP_AUDIO_HW"] == "1")
    )
    func playsAcrossARateJump() async throws {
        let songs = try [44100, 192_000, 44100].map { try Self.makeTone(rate: $0, seconds: 1) }
        defer { songs.forEach { try? FileManager.default.removeItem(at: $0) } }
        let engine = SFBPlaybackEngine()
        engine.setVolume(0)
        try engine.load(songs[0])
        try engine.enqueue(songs[1])
        try engine.enqueue(songs[2])
        engine.play()
        var rates: [Double] = []
        for _ in 0 ..< 70 {
            try await Task.sleep(for: .milliseconds(50))
            let rate = engine.currentConnectionFormat.sampleRate
            if rates.last != rate { rates.append(rate) }
        }
        #expect(rates == [44100, 192_000, 44100])
        engine.stop()
    }

    @MainActor
    private static func expectToPlay(_ url: URL) async throws {
        let engine = SFBPlaybackEngine()
        engine.setVolume(0)
        try engine.load(url)
        engine.play()
        var moved = false
        for _ in 0 ..< 20 where !moved {
            try await Task.sleep(for: .milliseconds(50))
            moved = engine.latestSpectrum().contains { $0 > 0 }
        }
        #expect(moved, "nothing of the song reached the spectrum")
        engine.stop()
    }

    private static func makeTone(rate: Double, seconds: Double = 2) throws -> URL {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tap-\(UUID().uuidString).wav")
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let frames = AVAudioFrameCount(rate * seconds)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let channels = try #require(buffer.floatChannelData)
        for frame in 0 ..< Int(frames) {
            let value = Float(sin(2 * .pi * 440 * Double(frame) / rate)) * 0.5
            channels[0][frame] = value
            channels[1][frame] = value
        }
        try file.write(from: buffer)
        return url
    }
}
