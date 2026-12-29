@testable import AudioEngine
import AVFAudio
import Decoding
import Foundation
import Testing

/// The real engine given a song that is not to start at its beginning. SFB opens a song on
/// a thread of its own and drops a seek that comes before it is done.
///
/// Needs an output device, like ``SFBReloadTests``, and is switched on the same way.
@MainActor
@Suite(
    "SFBSeekAfterLoadTests",
    .serialized,
    .enabled(if: ProcessInfo.processInfo.environment["MACAMP_AUDIO_HW"] == "1")
)
struct SFBSeekAfterLoadTests {
    /// FLAC as well: its decoder has to have decoded something before it can jump.
    @Test("a song starts where it was asked to", arguments: ["wav", "flac"])
    func startInTheMiddle(format: String) async throws {
        let url = try Self.makeSilence(seconds: 30, format: format)
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = SFBPlaybackEngine()
        try engine.load(source: DecoderSource(url: url), at: 12)
        #expect(abs(engine.currentTime - 12) < 0.1)
        try await Self.settle { (engine.player.currentTime ?? 0) > 0 }
        #expect(abs((engine.player.currentTime ?? 0) - 12) < 0.1)
        engine.setGlobalGain(-20)
        engine.play()
        try await Self.settle { (engine.player.currentTime ?? 0) > 12.2 }
        #expect((12.2 ..< 20).contains(engine.currentTime))
        engine.stop()
    }

    @Test("the next song still starts at its beginning")
    func nextSong() async throws {
        let first = try Self.makeSilence(seconds: 30)
        let second = try Self.makeSilence(seconds: 20)
        defer { for url in [first, second] {
            try? FileManager.default.removeItem(at: url)
        } }
        let engine = SFBPlaybackEngine()
        try engine.load(source: DecoderSource(url: first), at: 12)
        try await Self.settle { (engine.player.currentTime ?? 0) > 0 }
        try engine.load(second)
        try await Self.settle { abs((engine.player.totalTime ?? 0) - 20) < 0.1 }
        #expect((engine.player.currentTime ?? 0) < 0.1)
        engine.stop()
    }

    @Test("a song swapped for its karaoke version goes on from the same place")
    func reload() async throws {
        let first = try Self.makeSilence(seconds: 30)
        let second = try Self.makeSilence(seconds: 31)
        defer { for url in [first, second] {
            try? FileManager.default.removeItem(at: url)
        } }
        let engine = SFBPlaybackEngine()
        try engine.load(first)
        try await Self.settle { engine.player.totalTime != nil }
        try engine.reload(url: second, at: 12, resumePlaying: false)
        try await Self.settle { abs((engine.player.totalTime ?? 0) - 31) < 0.1 }
        #expect(abs((engine.player.currentTime ?? 0) - 12) < 0.1)
        engine.stop()
    }

    // MARK: - Helpers

    /// Waits until SFB's own thread has got there, for two seconds at the most.
    private static func settle(_ isDone: () -> Bool) async throws {
        for _ in 0 ..< 200 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private static func makeSilence(seconds: Double, format name: String = "wav") throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("seek-\(UUID().uuidString).\(name)")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let frames = AVAudioFrameCount(seconds * 8000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: name == "flac" ? kAudioFormatFLAC : kAudioFormatLinearPCM, AVSampleRateKey: 8000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
        ])
        try file.write(from: buffer)
        return url
    }
}
