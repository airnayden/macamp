#if os(macOS)
    @testable import AudioEngine
    import CoreAudio
    import Foundation
    import Testing

    /// A song that starts right after the output device changed its sample rate, which is what
    /// "Match the file" does. SFBAudioEngine 0.12.1 ended the app here: macOS stops the audio
    /// engine when the rate changes and says so a moment later, and a song starting in between
    /// had the engine running again while the player rewired its output.
    ///
    /// Uses the real output device, without a sound, and puts its rate back. Opt-in like
    /// ``TapLivenessDiagnostic``:
    ///   MACAMP_AUDIO_HW=1 swift test --filter DeviceRateChangeTests
    @MainActor
    @Suite(.serialized)
    struct DeviceRateChangeTests {
        @Test(
            "a song can start right after the device changed its rate",
            .enabled(if: ProcessInfo.processInfo.environment["MACAMP_AUDIO_HW"] == "1")
        )
        func startsAfterARateChange() async throws {
            let device = try #require(Self.value(
                AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)
            ))
            let original = try #require(Self.value(device, kAudioDevicePropertyNominalSampleRate, Float64(0)))
            defer { Self.setRate(original, of: device) }
            let url = try TapLivenessDiagnostic.makeSineWAV(seconds: 5, frequency: 440)
            defer { try? FileManager.default.removeItem(at: url) }

            let engine = SFBPlaybackEngine()
            engine.setVolume(0)
            try engine.load(url)
            engine.play()
            for round in 0 ..< 60 {
                Self.setRate(round.isMultiple(of: 2) ? 48000 : 44100, of: device)
                try await Task.sleep(for: .milliseconds(round * 7 % 90))
                try engine.load(url)
                engine.play()
                try await Task.sleep(for: .milliseconds(120))
            }

            try await Task.sleep(for: .milliseconds(600))
            let position = engine.currentTime
            try await Task.sleep(for: .milliseconds(400))
            #expect(engine.state == .playing)
            #expect(engine.currentTime > position, "the song goes on after the last change")
            engine.stop()
        }

        private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
            AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
        }

        private static func value<Value>(
            _ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ start: Value
        ) -> Value? {
            var address = address(selector)
            var size = UInt32(MemoryLayout<Value>.size)
            var value = start
            let status = AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
            return status == noErr ? value : nil
        }

        private static func setRate(_ rate: Float64, of device: AudioObjectID) {
            var address = address(kAudioDevicePropertyNominalSampleRate)
            var rate = rate
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Float64>.size), &rate)
        }
    }
#endif
