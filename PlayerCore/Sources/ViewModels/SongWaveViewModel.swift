// SongWaveViewModel — the loudness curve of the song that is playing.
//
// The shell calls `load` from a `.task(id:)` keyed on the current track, so a track
// change cancels the previous load. A curve measured before appears at once; a new one
// starts only after a short pause, so clicking through ten songs reads the one the
// listener stops at and not the nine on the way.
import Foundation
import Observation
import Services

/// Publishes the current track's loudness levels, `0...1`.
@MainActor
@Observable
public final class SongWaveViewModel {
    /// Empty until the curve is known, and for a song that cannot be read.
    public private(set) var levels: [Float] = []

    @ObservationIgnored private let provider: any WaveformProviding
    @ObservationIgnored private let settleDelay: Duration
    /// Increments on every ``load(_:)`` so a slow read for a track the listener already
    /// left cannot overwrite the newer one's curve.
    @ObservationIgnored private var generation = 0

    public init(provider: any WaveformProviding, settleDelay: Duration = .milliseconds(400)) {
        self.provider = provider
        self.settleDelay = settleDelay
    }

    /// Clears the previous curve and loads the one for `track`.
    public func load(_ track: TrackRef?) async {
        generation &+= 1
        let token = generation
        apply([])
        guard let track, track.isPlayable else { return }
        let source = track.decoderSource
        if let remembered = await provider.rememberedWaveform(for: source) {
            if token == generation { apply(remembered) }
            return
        }
        try? await Task.sleep(for: settleDelay)
        guard token == generation, !Task.isCancelled else { return }
        let measured = await provider.measureWaveform(for: source)
        guard token == generation, !Task.isCancelled, let measured else { return }
        apply(measured)
    }

    /// Equality-guarded: `@Observable` fires on same-value writes too.
    private func apply(_ next: [Float]) {
        guard next != levels else { return }
        levels = next
    }
}
