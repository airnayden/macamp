// AppEnvironment+Sound — the sound stays the way the listener left it, also after a restart.
import Foundation
import Observation

extension AppEnvironment {
    /// Puts back the preset, the hand-set faders, the loudness and the visualizer of the last
    /// time, and from then on writes down every change.
    func rememberSound(in settings: AppSettings) {
        equalizer.loadPresets()
        equalizer.applyPreset(named: settings.defaultEQPresetName)
        for (index, gain) in (settings.handSetGains ?? []).enumerated() {
            equalizer.setBandGain(index, dB: gain)
        }
        equalizer.setReplayGainMode(settings.replayGainMode)
        visualizer.setMode(settings.defaultVisualizerMode)
        followSound(settings)
    }

    /// `onChange` fires before the value is there and only once, hence the hop and the new start.
    private func followSound(_ settings: AppSettings) {
        withObservationTracking {
            _ = equalizer.selectedPresetName
            _ = equalizer.bandGains
            _ = equalizer.replayGainMode
            _ = visualizer.mode
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.writeDownSound(settings)
                self.followSound(settings)
            }
        }
    }

    private func writeDownSound(_ settings: AppSettings) {
        if let preset = equalizer.selectedPresetName {
            if settings.defaultEQPresetName != preset { settings.defaultEQPresetName = preset }
            if settings.handSetGains != nil { settings.handSetGains = nil }
        } else if settings.handSetGains != equalizer.bandGains {
            settings.handSetGains = equalizer.bandGains
        }
        if settings.replayGainMode != equalizer.replayGainMode { settings.replayGainMode = equalizer.replayGainMode }
        if settings.defaultVisualizerMode != visualizer.mode { settings.defaultVisualizerMode = visualizer.mode }
    }
}
