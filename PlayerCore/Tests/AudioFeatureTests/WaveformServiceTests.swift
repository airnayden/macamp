// The loudness curve: right shape, right part of the file, remembered, and stoppable.
import AVFAudio
import Decoding
import Foundation
import PlayerCoreTestSupport
@testable import Services
import Testing

@Suite("WaveformServiceTests")
struct WaveformServiceTests {
    private static let sampleRate = 8000.0

    // MARK: Shape

    @Test("a quiet half and a loud half stay a quiet half and a loud half")
    func followsLoudness() async throws {
        let bench = try Bench(samples: Self.tone(seconds: 10, level: 0.1) + Self.tone(seconds: 10, level: 0.8))
        let levels = try #require(await bench.service.measureWaveform(for: bench.source))
        #expect(levels.count == WaveformShape.levelCount)
        #expect(levels[40 ..< 160].allSatisfy { $0 < 0.1 })
        #expect(levels[240 ..< 360].allSatisfy { $0 > 0.9 })
    }

    @Test("a quiet recording fills the display as well as a loud one")
    func scalesToTheSong() async throws {
        let quiet = try Bench(samples: Self.tone(seconds: 5, level: 0.02))
        let loud = try Bench(samples: Self.tone(seconds: 5, level: 0.9))
        let quietLevels = try #require(await quiet.service.measureWaveform(for: quiet.source))
        let loudLevels = try #require(await loud.service.measureWaveform(for: loud.source))
        #expect(abs(quietLevels[200] - loudLevels[200]) < 0.05)
    }

    @Test("silence is flat, not noise turned up")
    func silence() {
        #expect(WaveformShape.levels(fromRMS: [0, 0, 0]) == [Float](repeating: 0, count: 400))
        #expect(WaveformShape.levels(fromRMS: [.nan, 0]).allSatisfy { $0 == 0 })
        #expect(WaveformShape.levels(fromRMS: []).isEmpty)
    }

    @Test("one click does not flatten the rest")
    func click() {
        var readings = [Float](repeating: 0.2, count: 2000)
        readings[700] = 1
        #expect(WaveformShape.levels(fromRMS: readings)[300] > 0.9)
    }

    @Test("a song shorter than the display still gives a full curve")
    func veryShort() {
        #expect(WaveformShape.levels(fromRMS: [0.5, 0.25]).count == 400)
    }

    // MARK: Parts of a file

    @Test("a cue track reads only its own part of the disc image")
    func cueSegment() async throws {
        let bench = try Bench(samples: Self.tone(seconds: 5, level: 0.8) + Self.tone(seconds: 5, level: 0.1)
            + Self.tone(seconds: 5, level: 0.8))
        let middle = DecoderSource(url: bench.url, frameRange: 41000 ..< 79000)
        let levels = try #require(await bench.service.measureWaveform(for: middle))
        #expect(levels.allSatisfy { $0 > 0.8 }, "the loud neighbours must not be measured")

        let toTheEnd = DecoderSource(url: bench.url, frameRange: 40000 ..< AVAudioFramePosition.max)
        let tail = try #require(await bench.service.measureWaveform(for: toTheEnd))
        #expect(tail[50] < 0.1)
        #expect(tail[350] > 0.9)
    }

    @Test("a very long item is sampled, not read from end to end")
    func longItem() async throws {
        let half = Int(WaveformPass.longestFullRead * 0.6 * Self.sampleRate)
        let samples = [Float](repeating: 0.05, count: half) + [Float](repeating: 0.7, count: half)
        let bench = try Bench(samples: samples)
        let levels = try #require(await bench.service.measureWaveform(for: bench.source))
        #expect(levels[100] < 0.1)
        #expect(levels[300] > 0.9)
        let whole = bench.provider.expectedDecodeCallCount(frameLength: WaveformPass.windowFrames)
        #expect(bench.provider.decodeCallCount <= WaveformShape.levelCount * WaveformPass.windowsPerSample)
        #expect(bench.provider.decodeCallCount < whole)
    }

    // MARK: Remembering

    @Test("a measured song is remembered, also by the next launch")
    func remembers() async throws {
        let bench = try Bench(samples: Self.tone(seconds: 3, level: 0.5))
        #expect(await bench.service.rememberedWaveform(for: bench.source) == nil)
        let measured = try #require(await bench.service.measureWaveform(for: bench.source))

        let nextLaunch = WaveformService(decoderProvider: bench.provider, directory: bench.directory)
        let remembered = try #require(await nextLaunch.rememberedWaveform(for: bench.source))
        #expect(remembered.count == measured.count)
        #expect(zip(remembered, measured).allSatisfy { abs($0 - $1) <= 1 / 255 })
    }

    @Test("an edited file is measured afresh")
    func forgetsEditedFiles() async throws {
        let bench = try Bench(samples: Self.tone(seconds: 3, level: 0.5))
        _ = await bench.service.measureWaveform(for: bench.source)
        try Data(repeating: 1, count: 99).write(to: bench.url)
        #expect(await bench.service.rememberedWaveform(for: bench.source) == nil)
    }

    @Test("two cue tracks of one file are remembered apart")
    func separatesSegments() async throws {
        let bench = try Bench(samples: Self.tone(seconds: 6, level: 0.5))
        let first = DecoderSource(url: bench.url, frameRange: 0 ..< 20000)
        let second = DecoderSource(url: bench.url, frameRange: 20000 ..< 40000)
        _ = await bench.service.measureWaveform(for: first)
        #expect(await bench.service.rememberedWaveform(for: first) != nil)
        #expect(await bench.service.rememberedWaveform(for: second) == nil)
    }

    @Test("old curves are dropped once there are too many")
    func prunes() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        for index in 0 ..< 12 {
            let file = directory.appendingPathComponent("\(index).wave")
            try Data([0]).write(to: file)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: Double(index))],
                ofItemAtPath: file.path
            )
        }
        let store = WaveformStore(directory: directory)
        store.prune(maximum: 20, keeping: 5)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).count == 12)
        store.prune(maximum: 10, keeping: 5)
        let left = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
        #expect(left == ["10.wave", "11.wave", "7.wave", "8.wave", "9.wave"])
    }

    // MARK: Failing and stopping

    @Test("an unreadable file gives nothing and leaves nothing behind")
    func unreadable() async throws {
        let bench = try Bench(samples: [])
        let broken = WaveformService(
            decoderProvider: FakeDecoderProvider(corruptExtensions: ["wav"]),
            directory: bench.directory
        )
        #expect(await broken.measureWaveform(for: bench.source) == nil)
        #expect(await broken.rememberedWaveform(for: bench.source) == nil)
    }

    @Test("skipping on stops the reading and remembers nothing")
    func cancels() async throws {
        let bench = try Bench(samples: [Float](repeating: 0.4, count: 9_000_000))
        let task = Task { await bench.service.measureWaveform(for: bench.source) }
        while bench.provider.decodeCallCount < 5 {
            await Task.yield()
        }
        task.cancel()
        #expect(await task.value == nil)
        #expect(bench.provider.decodeCallCount < bench.provider.expectedDecodeCallCount(frameLength: 2048))
        #expect(await bench.service.rememberedWaveform(for: bench.source) == nil)
    }

    // MARK: Bench

    /// A real (dummy) file for the fingerprint, synthetic samples for the audio.
    private final class Bench: Sendable {
        let provider: BufferDecoderProvider
        let service: WaveformService
        let directory: URL
        let url: URL

        var source: DecoderSource {
            DecoderSource(url: url)
        }

        init(samples: [Float]) throws {
            directory = FileManager.default.temporaryDirectory.appendingPathComponent("wave-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            url = directory.appendingPathComponent("song.wav")
            try Data([1, 2, 3]).write(to: url)
            provider = BufferDecoderProvider(samples: samples, sampleRate: WaveformServiceTests.sampleRate)
            service = WaveformService(decoderProvider: provider, directory: directory)
        }

        deinit {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    private static func tone(seconds: Double, level: Float) -> [Float] {
        (0 ..< Int(seconds * sampleRate)).map { level * Float(sin(Double($0) * 2 * .pi * 440 / sampleRate)) }
    }
}
