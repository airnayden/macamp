import CoreGraphics
@testable import DesignSystem
import Testing

@Suite("Hi-fi controls")
struct HiFiControlTests {
    @Test("the handle of a fader stays on its track, and the value under it is the one it shows")
    func fader() {
        let range = 0.2 ... 1.0
        #expect(HiFiFaderGeometry.position(of: 0.2, in: range, length: 218) == 9)
        #expect(HiFiFaderGeometry.position(of: 1, in: range, length: 218) == 209)
        #expect(HiFiFaderGeometry.position(of: 7, in: range, length: 218) == 209)
        for value in [0.2, 0.5, 0.61, 1] {
            let position = HiFiFaderGeometry.position(of: value, in: range, length: 218)
            let back = HiFiFaderGeometry.value(at: position, in: range, step: nil, length: 218)
            #expect(abs(back - value) < 0.0001)
        }
        #expect(HiFiFaderGeometry.value(at: -40, in: range, step: nil, length: 218) == 0.2)
        #expect(HiFiFaderGeometry.value(at: 900, in: range, step: nil, length: 218) == 1)
    }

    @Test("a fader with steps stops only on them, counted from its lower end")
    func faderSteps() {
        let value = HiFiFaderGeometry.value(at: 100, in: 1 ... 6, step: 1, length: 218)
        #expect(value == 3)
        // The last step does not fit, so the end of the range is the highest there is.
        #expect(HiFiFaderGeometry.value(at: 218, in: 0 ... 10, step: 4, length: 218) == 10)
    }

    @Test("a fader without a range or without a length does not divide by nothing")
    func emptyFader() {
        #expect(HiFiFaderGeometry.position(of: 3, in: 3 ... 3, length: 118) == 9)
        #expect(HiFiFaderGeometry.value(at: 5, in: 3 ... 3, step: 1, length: 0) == 3)
    }

    @Test("an upright fader has its most at the top, and reads whole decibels")
    func gainFader() {
        let fader = HiFiGainFaderGeometry(range: -12 ... 12, height: 134)
        #expect(fader.position(of: 12) == 7)
        #expect(fader.position(of: 0) == 67)
        #expect(fader.position(of: -12) == 127)
        #expect(fader.gain(at: 7) == 12)
        #expect(fader.gain(at: 67) == 0)
        #expect(fader.gain(at: 64) == 1)
        #expect(fader.gain(at: 500) == -12)
        for gain in stride(from: -12.0, through: 12, by: 1) {
            #expect(fader.gain(at: fader.position(of: gain)) == gain)
        }
    }

    @Test("a gain is written with its sign, and none has none", arguments: [
        (4.6, "+5"), (0.3, "0"), (-0.4, "0"), (-3, "-3"),
    ])
    func writtenGain(gain: Double, text: String) {
        #expect(HiFiGainFader.written(gain) == text)
    }

    @Test("a handle stays where it is taken hold of, and comes along when clicked beside it")
    func hold() {
        #expect(HiFiFaderGeometry.hold(at: 104, handleAt: 100) == 4)
        #expect(HiFiFaderGeometry.hold(at: 91, handleAt: 100) == -9)
        #expect(HiFiFaderGeometry.hold(at: 160, handleAt: 100) == 0)
    }

    @Test("a fader whose rest is in the middle falls into it from close by")
    func settles() {
        #expect(HiFiFaderGeometry.settled(0.05, in: -1 ... 1) == 0)
        #expect(HiFiFaderGeometry.settled(-0.05, in: -1 ... 1) == 0)
        #expect(HiFiFaderGeometry.settled(0.08, in: -1 ... 1) == 0.08)
        #expect(HiFiFaderGeometry.settled(-1, in: -1 ... 1) == -1)
    }
}
