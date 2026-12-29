@testable import DesignSystem
import Testing

@Suite("Word shade")
struct WordShadeTests {
    private let length = Double(WordShadeMask.inset * 2 + 2)

    @Test("the shade is full behind the words and gone at both ends")
    func ends() {
        #expect(WordShadeMask.alpha(at: length / 2, length: length) == 1)
        #expect(WordShadeMask.alpha(at: 0, length: length) == 0)
        #expect(WordShadeMask.alpha(at: length, length: length) == 0)
        #expect(WordShadeMask.alpha(at: 12, length: length) == WordShadeMask.alpha(at: length - 12, length: length))
    }

    @Test("it fades without a visible edge")
    func smooth() {
        var previous = 0.0
        for position in 0 ... WordShadeMask.inset {
            let value = WordShadeMask.alpha(at: Double(position), length: length)
            #expect(value >= previous)
            #expect(value - previous < 0.03)
            previous = value
        }
    }

    @Test("the first letter already stands on nearly the whole shade")
    func firstLetter() {
        #expect(WordShadeMask.alpha(at: Double(WordShadeMask.reach), length: length) > 0.9)
    }

    @Test("there is a mask to stretch")
    func image() {
        #expect(WordShadeMask.image?.width == WordShadeMask.inset * 2 + 2)
    }
}
