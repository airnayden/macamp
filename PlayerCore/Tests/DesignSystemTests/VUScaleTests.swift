import DesignSystem
import Testing

@Suite("Level needles")
struct VUScaleTests {
    @Test("the needle points at the mark the sound has")
    func marks() {
        for mark in VUScale.marks {
            #expect(abs(VUScale.angle(forLevel: VUScale.zeroLevel + mark.value) - mark.angle) < 0.001)
        }
        #expect(VUScale.marks.map(\.label) == ["-20", "-10", "-7", "-5", "-3", "0", "+3"])
        #expect(VUScale.marks.first { $0.value == 0 }?.angle == VUScale.redAngle)
    }

    @Test("louder is always further right, and it stays on the dial")
    func order() {
        var previous = VUScale.restAngle
        for level in stride(from: -90.0, through: 20, by: 0.5) {
            let angle = VUScale.angle(forLevel: level)
            #expect(angle >= previous)
            #expect((VUScale.restAngle ... VUScale.stopAngle).contains(angle))
            previous = angle
        }
        #expect(VUScale.angle(forLevel: -.infinity) == VUScale.restAngle)
        #expect(VUScale.angle(forLevel: .nan) == VUScale.restAngle)
    }

    @Test("it gets there in about a third of a second and hardly overshoots")
    func movement() {
        var needle = VUNeedle()
        #expect(needle.isAtRest)
        for _ in 0 ..< 3 {
            needle.follow(20, elapsed: 1.0 / 30)
        }
        #expect(needle.angle < 10)
        #expect(!needle.isAtRest)
        var highest = needle.angle
        for _ in 0 ..< 9 {
            needle.follow(20, elapsed: 1.0 / 30)
            highest = max(highest, needle.angle)
        }
        #expect(abs(needle.angle - 20) < 1.5)
        #expect(highest < 22)
    }

    @Test("it comes back to its pin, however slowly the screen is drawn")
    func rest() {
        for frame in [1.0 / 120, 1.0 / 30, 0.2, 5] {
            var needle = VUNeedle()
            for _ in 0 ..< 200 {
                needle.follow(40, elapsed: frame)
            }
            #expect(abs(needle.angle - 40) < 0.1)
            for _ in 0 ..< 400 {
                needle.follow(VUScale.restAngle, elapsed: frame)
            }
            #expect(needle.isAtRest)
        }
    }
}
