import Testing
@testable import ViewModels

@Suite("Tape")
struct TapeTests {
    @Test("the tape turns where half of the playing time is closest, between two songs")
    func turn() {
        #expect(Tape(lengths: [100, 100, 100, 100]).turnIndex == 2)
        #expect(Tape(lengths: [300, 50, 50]).turnIndex == 1)
        #expect(Tape(lengths: [50, 50, 300]).turnIndex == 2)
    }

    @Test("one song, or none, has no back")
    func short() {
        #expect(!Tape(lengths: [200]).hasBack)
        #expect(Tape(lengths: [200]).firstSong(afterTurningFrom: .front) == nil)
        #expect(!Tape(lengths: []).hasBack)
        #expect(Tape(lengths: []).position(song: 0, elapsed: 0) == nil)
    }

    @Test("every song is on exactly one side and the two sides add up")
    func sides() throws {
        let lengths: [Double?] = [180, 200, 95, 240, 610, 30, 150]
        let tape = Tape(lengths: lengths)
        let front = try #require(tape.position(song: 0, elapsed: 0))
        let back = try #require(tape.position(song: tape.turnIndex, elapsed: 0))
        #expect(front.side == .front)
        #expect(back.side == .back)
        #expect(front.left + back.left == lengths.compactMap(\.self).reduce(0, +))
        #expect((0 ..< lengths.count).allSatisfy {
            (tape.side(ofSong: $0) == .front) == ($0 < tape.turnIndex)
        })
    }

    @Test("what is left counts down over the songs of the side")
    func position() throws {
        let tape = Tape(lengths: [100, 100, 100, 100])
        let start = try #require(tape.position(song: 1, elapsed: 25))
        #expect(start == Tape.Position(side: .front, played: 125, left: 75))
        #expect(start.share == 0.625)
        // A player reports a little more than the length now and then.
        let past = try #require(tape.position(song: 1, elapsed: 130))
        #expect(past.left == 0)
        #expect(past.share == 1)
        #expect(tape.position(song: 4, elapsed: 0) == nil)
        #expect(tape.position(song: -1, elapsed: 0) == nil)
    }

    @Test("turning over goes to the start of the other side")
    func turningOver() {
        let tape = Tape(lengths: [100, 100, 100, 100])
        #expect(tape.firstSong(afterTurningFrom: .front) == 2)
        #expect(tape.firstSong(afterTurningFrom: .back) == 0)
    }

    @Test("a song of unknown length counts as a usual one")
    func unknown() {
        #expect(Tape(lengths: [100, nil, 0, 100]) == Tape(lengths: [100, 100, 100, 100]))
        #expect(Tape(lengths: [nil, nil]) == Tape(lengths: [Tape.unknownLength, Tape.unknownLength]))
    }
}
