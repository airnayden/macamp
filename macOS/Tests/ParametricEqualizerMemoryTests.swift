import AudioEngine
import Foundation
@testable import MacAMP
import Persistence
import Testing
import ViewModels

/// The filters for headphones outlast the launch. Each test has preferences of its own.
@MainActor
@Suite("Headphone filters are remembered")
struct ParametricEqualizerMemoryTests {
    private let bell = ParametricFilter(type: .peaking, frequency: 105, gainDB: -3.4, qFactor: 0.7)

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "com.example.macamp.tests.parametric.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    private func launch(_ defaults: UserDefaults) -> (model: ParametricEQViewModel, engine: FakePlaybackEngine) {
        let engine = FakePlaybackEngine()
        let model = ParametricEQViewModel(engine: engine, presetStore: NoPresets())
        model.remember(in: defaults)
        return (model, engine)
    }

    @Test("the next launch plays through the same filters")
    func filtersComeBack() throws {
        try withDefaults { defaults in
            let first = launch(defaults).model
            first.setMode(.parametric)
            first.addFilter(bell)
            first.setPreamp(-6.1)
            first.savePreset(named: "HD 650")

            let next = launch(defaults)
            #expect(next.model.state == first.state)
            #expect(next.model.selectedPresetName == "HD 650")
            #expect(next.engine.parametricConfiguration?.filters == [bell])
            #expect(abs(next.engine.gainComposer.parametricPreampDB + 6.1) < 0.0001)
        }
    }

    @Test("switched off, they are kept but not played")
    func switchedOff() throws {
        try withDefaults { defaults in
            let first = launch(defaults).model
            first.setMode(.parametric)
            first.addFilter(bell)
            first.setMode(.graphic)

            let next = launch(defaults)
            #expect(next.model.filters == [bell])
            #expect(!next.model.isParametricActive)
            #expect(next.engine.parametricConfiguration == nil)
        }
    }

    @Test("a first launch and an unreadable value start without filters, and write nothing")
    func nothingStored() throws {
        try withDefaults { defaults in
            #expect(launch(defaults).model.state == ParametricEQState())
            #expect(defaults.object(forKey: AppSettingsKeys.parametricEqualizer) == nil)
            defaults.set(Data("{".utf8), forKey: AppSettingsKeys.parametricEqualizer)
            #expect(launch(defaults).model.state == ParametricEQState())
        }
    }
}

private struct NoPresets: ParametricEQPresetStoring {
    func loadAll() throws -> [ParametricEQPreset] {
        []
    }

    func save(_: ParametricEQPreset) throws {}
    func delete(named _: String) throws {}
}
