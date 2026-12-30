import Testing
@testable import Visualizer

@Suite("Peak hold")
struct PeakHoldTests {
    @Test("a peak rests before it falls, falls faster and faster, and never below its bar")
    func fall() {
        var hold = PeakHold()
        #expect(hold.step([0.8, 0.1], elapsed: 0) == [0.8, 0.1])

        #expect(hold.step([0.2, 0.1], elapsed: 0.2)[0] == 0.8)
        #expect(hold.step([0.2, 0.1], elapsed: 0.3)[0] == 0.8) // the rest is over with this one

        let first = hold.step([0.2, 0.1], elapsed: 0.1)[0]
        let second = hold.step([0.2, 0.1], elapsed: 0.1)[0]
        let third = hold.step([0.2, 0.1], elapsed: 0.1)[0]
        #expect(first < 0.8)
        #expect(first - second > 0.8 - first)
        #expect(second - third > first - second)

        for _ in 0 ..< 60 {
            #expect(hold.step([0.2, 0.1], elapsed: 0.1)[0] >= 0.2)
        }
        #expect(hold.step([0.2, 0.1], elapsed: 0.1) == [0.2, 0.1])
    }

    @Test("a louder bar takes its peak along at once")
    func rise() {
        var hold = PeakHold()
        _ = hold.step([0.3], elapsed: 0)
        #expect(hold.step([0.9], elapsed: 0.016) == [0.9])
        #expect(hold.step([0], elapsed: 0.4) == [0.9])
    }

    @Test("another number of bars starts anew")
    func anotherNumber() {
        var hold = PeakHold()
        _ = hold.step([1, 1], elapsed: 0)
        #expect(hold.step([0.1, 0.2, 0.3], elapsed: 0.016) == [0.1, 0.2, 0.3])
    }
}
