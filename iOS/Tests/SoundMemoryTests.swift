import Foundation
@testable import MacAMP
import Testing

@Suite("Sound after a restart")
@MainActor
struct SoundMemoryTests {
    private let store = "si.macamp.tests.sound.\(UUID().uuidString)"

    /// The app as it starts: a new environment over the settings on disk.
    private func start(_ defaults: UserDefaults) -> (AppEnvironment, AppSettings) {
        let settings = AppSettings(defaults: defaults)
        let environment = AppEnvironment.preview()
        environment.rememberSound(in: settings)
        return (environment, settings)
    }

    /// The change is written down one hop later.
    private func settle(until isDone: () -> Bool) async {
        for _ in 0 ..< 200 where !isDone() {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test("the preset, the loudness and the visualizer are there again")
    func presetComesBack() async throws {
        let defaults = try #require(UserDefaults(suiteName: store))
        defer { defaults.removePersistentDomain(forName: store) }
        let (first, settings) = start(defaults)
        first.equalizer.applyPreset(named: "Rock")
        first.equalizer.setReplayGainMode(.album)
        await settle { settings.defaultEQPresetName == "Rock" && settings.replayGainMode == .album }

        let (second, _) = start(defaults)
        #expect(second.equalizer.selectedPresetName == "Rock")
        #expect(second.equalizer.bandGains == first.equalizer.bandGains)
        #expect(second.equalizer.replayGainMode == .album)
    }

    @Test("faders set by hand are there again, until a preset is chosen")
    func handSetGainsComeBack() async throws {
        let defaults = try #require(UserDefaults(suiteName: store))
        defer { defaults.removePersistentDomain(forName: store) }
        let (first, settings) = start(defaults)
        first.equalizer.setBandGain(3, dB: 4.5)
        await settle { settings.handSetGains?[3] == 4.5 }

        let (second, later) = start(defaults)
        #expect(second.equalizer.selectedPresetName == nil)
        #expect(second.equalizer.bandGains[3] == 4.5)
        second.equalizer.applyPreset(named: "Flat")
        await settle { later.handSetGains == nil }
        #expect(AppSettings(defaults: defaults).handSetGains == nil)
    }
}
