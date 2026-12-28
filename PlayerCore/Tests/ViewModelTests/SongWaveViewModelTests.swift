// Which song's curve is on the display, and how little is read to get it there.
import Decoding
import Foundation
import Services
import Testing
import ViewModels

@MainActor
@Suite("SongWaveViewModelTests")
struct SongWaveViewModelTests {
    @Test("a remembered curve appears without reading the song")
    func usesMemory() async {
        let provider = ScriptedWaveforms(remembered: ["/one.flac": [0.5]], measured: [:])
        let model = SongWaveViewModel(provider: provider, settleDelay: .zero)
        await model.load(TrackRef(filePath: "/one.flac"))
        #expect(model.levels == [0.5])
        #expect(await provider.measuredPaths.isEmpty)
    }

    @Test("an unknown song is measured")
    func measures() async {
        let provider = ScriptedWaveforms(remembered: [:], measured: ["/one.flac": [0.7]])
        let model = SongWaveViewModel(provider: provider, settleDelay: .zero)
        await model.load(TrackRef(filePath: "/one.flac"))
        #expect(model.levels == [0.7])
    }

    @Test("the last song's curve never stays under the next song")
    func clears() async {
        let provider = ScriptedWaveforms(remembered: ["/one.flac": [0.5]], measured: [:])
        let model = SongWaveViewModel(provider: provider, settleDelay: .zero)
        await model.load(TrackRef(filePath: "/one.flac"))
        await model.load(TrackRef(filePath: "/unreadable.flac"))
        #expect(model.levels.isEmpty)
        await model.load(TrackRef(filePath: "/one.flac"))
        await model.load(nil)
        #expect(model.levels.isEmpty)
    }

    @Test("a song whose file is gone is not even tried")
    func skipsMissingFiles() async {
        let provider = ScriptedWaveforms(remembered: [:], measured: ["/one.flac": [0.7]])
        let model = SongWaveViewModel(provider: provider, settleDelay: .zero)
        await model.load(TrackRef(filePath: "/one.flac", availability: .missing))
        #expect(model.levels.isEmpty)
        #expect(await provider.measuredPaths.isEmpty)
    }

    @Test("clicking through songs reads only the one the listener stops at")
    func settles() async {
        let provider = ScriptedWaveforms(remembered: [:], measured: ["/one.flac": [0.1], "/two.flac": [0.2]])
        let model = SongWaveViewModel(provider: provider, settleDelay: .milliseconds(200))
        let first = Task { await model.load(TrackRef(filePath: "/one.flac")) }
        try? await Task.sleep(for: .milliseconds(20))
        first.cancel()
        await model.load(TrackRef(filePath: "/two.flac"))
        await first.value
        #expect(model.levels == [0.2])
        #expect(await provider.measuredPaths == ["/two.flac"])
    }
}

private actor ScriptedWaveforms: WaveformProviding {
    private let remembered: [String: [Float]]
    private let measured: [String: [Float]]
    private(set) var measuredPaths: [String] = []

    init(remembered: [String: [Float]], measured: [String: [Float]]) {
        self.remembered = remembered
        self.measured = measured
    }

    func rememberedWaveform(for source: DecoderSource) -> [Float]? {
        remembered[source.url.path]
    }

    func measureWaveform(for source: DecoderSource) -> [Float]? {
        measuredPaths.append(source.url.path)
        return measured[source.url.path]
    }
}
