import AVFAudio
import Decoding
import Foundation
import Testing

/// SFB's FLAC decoder never comes back from a jump made before it has decoded anything, so
/// these would not fail but hang; hence the time limit.
@Suite("Jumping in a FLAC file that was only just opened", .timeLimit(.minutes(1)))
struct FLACSeekBeforeDecodingTests {
    private static let rate = 8000.0

    @Test("the sound from there on is decoded")
    func seekFirst() throws {
        let url = try Self.makeRamp(seconds: 4)
        defer { try? FileManager.default.removeItem(at: url) }
        let decoder = try SFBDecoderProvider().makeDecoder(for: url)
        try decoder.seek(toFrame: 20000)
        #expect(decoder.framePosition == 20000)
        #expect(try Self.firstSample(of: decoder) == Self.sample(at: 20000))
        #expect(decoder.framePosition > 20000)
    }

    @Test("a later song of an album in one file is decoded")
    func region() throws {
        let url = try Self.makeRamp(seconds: 4)
        defer { try? FileManager.default.removeItem(at: url) }
        let decoder = try SFBDecoderProvider().makeDecoder(for: DecoderSource(url: url, frameRange: 12000 ..< 24000))
        #expect(decoder.frameLength == 12000)
        #expect(try Self.firstSample(of: decoder) == Self.sample(at: 12000))
    }

    // MARK: - Helpers

    /// Each sample says where it is, so that being off by one shows.
    private static func sample(at frame: Int) -> Int16 {
        Int16(frame % 30000)
    }

    private static func firstSample(of decoder: any PCMDecoding) throws -> Int16 {
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: decoder.processingFormat, frameCapacity: 256))
        try decoder.decode(into: buffer, frameLength: 256)
        try #require(buffer.frameLength == 256)
        // Whole numbers, 16 bits of them at the top of 32.
        let samples = try #require(buffer.audioBufferList.pointee.mBuffers.mData?.assumingMemoryBound(to: Int32.self))
        return Int16(samples[0] >> 16)
    }

    private static func makeRamp(seconds: Double) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ramp-\(UUID().uuidString).flac")
        let file = try AVAudioFile(
            forWriting: url,
            settings: [
                AVFormatIDKey: kAudioFormatFLAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
            ],
            commonFormat: .pcmFormatInt16,
            interleaved: true
        )
        let frames = Int(seconds * rate)
        let buffer = try #require(AVAudioPCMBuffer(
            pcmFormat: file.processingFormat,
            frameCapacity: AVAudioFrameCount(frames)
        ))
        buffer.frameLength = AVAudioFrameCount(frames)
        let samples = try #require(buffer.int16ChannelData)
        for frame in 0 ..< frames {
            samples[0][frame] = sample(at: frame)
        }
        try file.write(from: buffer)
        return url
    }
}
