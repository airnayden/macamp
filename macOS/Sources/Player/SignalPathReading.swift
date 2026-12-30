// SignalPathReading — what the sound goes through right now, read from the parts of the app
// that own each value.
//
// Two places show it: the panel behind the format in the player bar, and the display of the
// Sound screen. What it means is decided by `SignalPathModel` in PlayerCore.
import AudioEngine
import AVFAudio
import CoreAudio
import Persistence
import Services
import ViewModels

@MainActor
enum SignalPathReading {
    /// The gain figures come from `GainComposer` — the composed total is read, never re-summed
    /// from its four contributors.
    ///
    /// - Parameters:
    ///   - record: the playing track's full record, which carries the bit depth a `TrackRef`
    ///     does not.
    ///   - deviceRate: from ``deviceRate(_:)``.
    static func inputs(_ environment: AppEnvironment, record: TrackRecord?, deviceRate: Double?) -> SignalPathInputs {
        let track = environment.player.currentTrack
        let composer = environment.engine.gainComposer
        let connection = environment.engine.currentConnectionFormat
        let parametric = environment.parametricEqualizer
        return SignalPathInputs(
            codec: track.map { URL(fileURLWithPath: $0.filePath).pathExtension },
            sourceSampleRate: track?.sampleRate ?? record?.sampleRate,
            sourceBitDepth: record?.bitDepth,
            sourceBitrate: track?.bitrate ?? record?.bitrate,
            composedGainDB: composer.composedGainDB,
            replayGainDB: composer.replayGainDB,
            graphicBandGains: environment.equalizer.bandGains,
            // The bank is only in the chain while its mode is on.
            parametricConfiguration: parametric.isParametricActive ? parametric.configuration : nil,
            // The STAGE, not the preference: `crossfeedLevel` is `nil` whenever the node
            // is not in the chain, so a switch that is on while the unit failed to
            // install reads here as off — which is what the signal path actually is.
            crossfeedEnabled: environment.engine.crossfeedLevel != nil,
            pan: environment.player.balance,
            connectionSampleRate: connection.sampleRate,
            connectionChannelCount: Int(connection.channelCount),
            deviceNominalRate: deviceRate
        )
    }

    /// One HAL read, off the main actor, only while somebody is looking.
    ///
    /// `CoreAudioNominalRate.current` is a synchronous C call that can block for
    /// milliseconds, so it is never run on the main actor. A device that refuses
    /// the property gives `nil`, which the model shows as unknown and treats as
    /// "cannot claim a direct path" — never as a match.
    static func deviceRate(_ environment: AppEnvironment) async -> Double? {
        guard let deviceID = environment.engine.outputDeviceID else { return nil }
        let object = AudioObjectID(deviceID)
        return await Task.detached { try? CoreAudioNominalRate.current(of: object) }.value
    }
}
