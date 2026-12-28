// The arithmetic behind the display's wave and the volume knob.
import CoreGraphics
import DesignSystem
import Testing

@Suite("SongWaveTests")
struct SongWaveTests {
    // MARK: Rows

    @Test("an unmeasured song is a flat line, one cell high")
    func unmeasured() {
        #expect(SongWaveGeometry.rows(for: [], columns: 5) == [1, 1, 1, 1, 1])
        #expect(SongWaveGeometry.rows(for: [], columns: 0).isEmpty)
    }

    @Test("full level fills the column, silence keeps one cell")
    func fullAndSilent() {
        #expect(SongWaveGeometry.rows(for: [1, 0], columns: 2) == [SongWaveGeometry.rowCount, 1])
    }

    @Test("a short hit survives in a narrow window")
    func keepsPeaks() {
        var levels = [Float](repeating: 0, count: 400)
        levels[203] = 1
        let rows = SongWaveGeometry.rows(for: levels, columns: 40)
        #expect(rows.count == 40)
        #expect(rows.max() == SongWaveGeometry.rowCount)
        #expect(rows.count(where: { $0 > 1 }) == 1)
    }

    @Test("a window wider than the measurement still fills every column")
    func upsamples() {
        #expect(SongWaveGeometry.rows(for: [1, 0.5], columns: 9).count == 9)
    }

    @Test("broken readings cannot escape the display")
    func clampsBadValues() {
        let rows = SongWaveGeometry.rows(for: [.nan, .infinity, 7, -3], columns: 4)
        #expect(rows.allSatisfy { (1 ... SongWaveGeometry.rowCount).contains($0) })
    }

    @Test("the wave grows from flat to full")
    func rise() {
        #expect(SongWaveGeometry.rows(for: [1], columns: 1, rise: 0) == [1])
        #expect(SongWaveGeometry.rows(for: [1], columns: 1, rise: 0.5) == [SongWaveGeometry.rowCount / 2])
    }

    // MARK: Ruler

    @Test("minute marks for an ordinary song, wider steps when they would crowd")
    func markSteps() {
        #expect(SongWaveGeometry.markStep(duration: 241, width: 420) == 60)
        #expect(SongWaveGeometry.markStep(duration: 241, width: 150) == 120)
        #expect(SongWaveGeometry.markStep(duration: 40, width: 420) == 15)
        #expect(SongWaveGeometry.markStep(duration: 3 * 3600, width: 420) == 1800)
        #expect(SongWaveGeometry.markStep(duration: 0, width: 420) > 0)
    }

    // MARK: Most replayed

    @Test("the hotspot surrounds the peak and stops where interest drops")
    func hotspot() throws {
        var heat = [Float](repeating: 0.1, count: 100)
        for index in 60 ..< 70 {
            heat[index] = 0.9
        }
        heat[64] = 1
        let spot = try #require(SongWaveGeometry.hotspot(in: heat))
        #expect(spot.lowerBound == 0.6)
        #expect(spot.upperBound == 0.7)
    }

    @Test("an even history has no best part")
    func evenHistory() {
        #expect(SongWaveGeometry.hotspot(in: [Float](repeating: 1, count: 100)) == nil)
        #expect(SongWaveGeometry.hotspot(in: [Float](repeating: 0, count: 100)) == nil)
        #expect(SongWaveGeometry.hotspot(in: []) == nil)
    }

    @Test("the hotspot never claims more than a quarter of the song")
    func hotspotLimit() throws {
        var heat = [Float](repeating: 0.9, count: 100)
        heat[0] = 0
        heat[50] = 1
        let spot = try #require(SongWaveGeometry.hotspot(in: heat))
        #expect(spot.upperBound - spot.lowerBound <= 0.25 + 1e-9)
        #expect(spot.contains(0.505))
    }

    // MARK: Knob

    @Test("the pointer sweeps from the lower left to the lower right")
    func knobAngles() {
        #expect(HiFiKnobGeometry.angle(for: 0) == -135)
        #expect(HiFiKnobGeometry.angle(for: 0.5) == 0)
        #expect(HiFiKnobGeometry.angle(for: 1) == 135)
        #expect(HiFiKnobGeometry.angle(for: 4) == 135)
    }

    @Test("only silence leaves the ring dark")
    func knobMarks() {
        #expect(HiFiKnobGeometry.litMarks(for: 0) == 0)
        #expect(HiFiKnobGeometry.litMarks(for: 0.001) == 1)
        #expect(HiFiKnobGeometry.litMarks(for: 1) == HiFiKnobGeometry.markCount)
    }

    @Test("up and right turn it up, down and left turn it down, and it stops at the ends")
    func knobDrag() {
        #expect(HiFiKnobGeometry.value(from: 0.5, translation: CGSize(width: 0, height: -40)) == 0.75)
        #expect(HiFiKnobGeometry.value(from: 0.5, translation: CGSize(width: -40, height: 0)) == 0.25)
        #expect(HiFiKnobGeometry.value(from: 0.5, translation: CGSize(width: 900, height: 0)) == 1)
        #expect(HiFiKnobGeometry.value(from: 0.5, translation: CGSize(width: 0, height: 900)) == 0)
    }
}
