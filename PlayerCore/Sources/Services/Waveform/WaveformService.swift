// WaveformService — the production ``WaveformProviding``.
//
// The reading runs detached at utility priority, the tier every other offline pass uses,
// so it yields to playback and to the interface. A detached task does not inherit
// cancellation, hence the handler: skipping to the next song stops the read of the last.
//
// PlayerCore portability: Decoding + Foundation.
import Decoding
import Foundation

public actor WaveformService: WaveformProviding {
    private let decoderProvider: any DecoderProviding
    private let store: WaveformStore
    private var hasPruned = false

    /// - Parameter directory: where measured curves are remembered. Created on first use.
    public init(decoderProvider: any DecoderProviding, directory: URL) {
        self.decoderProvider = decoderProvider
        store = WaveformStore(directory: directory)
    }

    public func rememberedWaveform(for source: DecoderSource) -> [Float]? {
        store.load(source)
    }

    public func measureWaveform(for source: DecoderSource) async -> [Float]? {
        let pass = WaveformPass(decoderProvider: decoderProvider)
        let work = Task.detached(priority: .utility) { try await pass.run(source) }
        let outcome = await withTaskCancellationHandler {
            await work.result
        } onCancel: {
            work.cancel()
        }
        guard let levels = try? outcome.get(), !levels.isEmpty else { return nil }
        store.save(levels, for: source)
        if !hasPruned {
            hasPruned = true
            store.prune()
        }
        return levels
    }
}
