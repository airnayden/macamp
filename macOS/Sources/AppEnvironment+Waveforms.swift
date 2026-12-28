import Decoding
import Foundation
import Services

/// The loudness curves behind the wave in the player bar.
extension AppEnvironment {
    /// Each song is read once, when it is first played. The curve is then kept in the
    /// caches folder, where macOS may clear it at any time: it is simply read again.
    static func makeWaveforms() -> any WaveformProviding {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return WaveformService(
            decoderProvider: SFBDecoderProvider(),
            directory: caches.appendingPathComponent("MacAMP/Waveforms", isDirectory: true)
        )
    }
}
