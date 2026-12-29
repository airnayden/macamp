import Testing
@testable import Visualizer

@Suite("Stage lights")
struct StageLightsTests {
    private let tick = 1.0 / 30

    private func bands(_ level: Float) -> [Float] {
        [Float](repeating: level, count: 128)
    }

    private func run(_ lights: inout StageLights, _ spectrum: [Float], seconds: Double) {
        for _ in 0 ..< Int(seconds / tick) {
            lights.step(spectrum: spectrum, elapsed: tick)
        }
    }

    @Test("music turns the lights on, silence turns them off")
    func onAndOff() {
        var lights = StageLights()
        run(&lights, bands(0.8), seconds: 2)
        #expect(lights.glow > 0.4)
        #expect(lights.towers.allSatisfy { $0 > 0.8 })
        #expect(!lights.isOut)
        run(&lights, [], seconds: 4)
        #expect(lights.isOut)
    }

    @Test("a beat stands out from steady bass")
    func beat() {
        var lights = StageLights()
        run(&lights, bands(0.6), seconds: 6)
        let steady = lights
        run(&lights, bands(0.75), seconds: 0.15)
        #expect(lights.glow > steady.glow + 0.15)
        #expect(lights.tail > steady.tail + 0.15)
    }

    @Test("low notes light the left of the skyline and high notes the right")
    func skyline() {
        var low = StageLights()
        run(&low, (0 ..< 128).map { $0 < 45 ? 0.8 : 0 }, seconds: 1)
        #expect(low.towers[0] > 0.8)
        #expect(low.towers[8] < 0.1)
        var high = StageLights()
        run(&high, (0 ..< 128).map { $0 > 95 ? 0.8 : 0 }, seconds: 1)
        #expect(high.towers[0] < 0.1)
        #expect(high.towers[8] > 0.8)
    }

    @Test("the lights swell, they never flash")
    func noFlashing() {
        var lights = StageLights()
        var spectrumIsLoud = false
        var steepestFall = 0.0
        // Eight hits a second, louder than any real record.
        for frame in 0 ..< 300 {
            if frame.isMultiple(of: 2) { spectrumIsLoud.toggle() }
            let before = lights.glow
            lights.step(spectrum: bands(spectrumIsLoud ? 1 : 0), elapsed: tick)
            steepestFall = max(steepestFall, before - lights.glow)
        }
        #expect(steepestFall < 0.07)
    }

    @Test("a stalled screen or a broken clock does no harm")
    func oddTimes() {
        var lights = StageLights()
        lights.step(spectrum: bands(1), elapsed: 60)
        #expect((0 ... 1).contains(lights.glow))
        let before = lights
        lights.step(spectrum: bands(0), elapsed: 0)
        lights.step(spectrum: bands(0), elapsed: .nan)
        #expect(lights == before)
        lights.step(spectrum: [0.5], elapsed: tick)
        #expect(lights.towers.count == StageLights.towerCount)
    }
}
