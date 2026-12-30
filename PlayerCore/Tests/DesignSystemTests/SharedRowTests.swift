@testable import DesignSystem
import Testing

@Suite("Shared row")
struct SharedRowTests {
    @Test("Children that fit are equally wide")
    func equal() {
        #expect(SharedRow.widths(for: [40, 60, 90], in: 300) == [100, 100, 100])
    }

    @Test("A long one takes room from the short ones")
    func long() {
        #expect(SharedRow.widths(for: [40, 50, 140], in: 300) == [80, 80, 140])
    }

    @Test("Two long ones leave the rest to the third")
    func twoLong() {
        #expect(SharedRow.widths(for: [130, 105, 40], in: 300) == [130, 105, 65])
    }

    @Test("When nothing fits everyone gives the same share")
    func tooMuch() {
        #expect(SharedRow.widths(for: [100, 200, 300], in: 300) == [50, 100, 150])
        #expect(SharedRow.widths(for: [], in: 300).isEmpty)
    }
}
