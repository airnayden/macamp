import Testing
@testable import ViewModels

@Suite("Tape")
struct TapeTests {
    @Test("the tape turns where half of the playing time is closest, between two songs")
    func turn() {
        #expect(Tape(lengths: [100, 100, 100, 100], on: .halves).turnIndex == 2)
        #expect(Tape(lengths: [300, 50, 50], on: .halves).turnIndex == 1)
        #expect(Tape(lengths: [50, 50, 300], on: .halves).turnIndex == 2)
    }

    @Test("one song, or none, has no back")
    func short() {
        #expect(!Tape(lengths: [200], on: .halves).hasBack)
        #expect(Tape(lengths: [200], on: .halves).firstSong(afterTurningFrom: .front) == nil)
        #expect(!Tape(lengths: [], on: .halves).hasBack)
        #expect(Tape(lengths: []).position(song: 0, elapsed: 0) == nil)
        #expect(Tape(lengths: []).side(ofSong: 0) == .front)
        #expect(Tape(lengths: [], on: .sides(seconds: 1380)).side(ofSong: 0) == .front)
    }

    @Test("every song is on exactly one side and the two sides add up")
    func sides() throws {
        let lengths: [Double?] = [180, 200, 95, 240, 610, 30, 150]
        let tape = Tape(lengths: lengths, on: .halves)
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
        let tape = Tape(lengths: [100, 100, 100, 100], on: .halves)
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
        let tape = Tape(lengths: [100, 100, 100, 100], on: .halves)
        #expect(tape.firstSong(afterTurningFrom: .front) == 2)
        #expect(tape.firstSong(afterTurningFrom: .back) == 0)
    }

    @Test("a song of unknown length counts as a usual one")
    func unknown() {
        #expect(Tape(lengths: [100, nil, 0, 100]) == Tape(lengths: [100, 100, 100, 100]))
        #expect(Tape(lengths: [nil, nil]) == Tape(lengths: [Tape.unknownLength, Tape.unknownLength]))
    }

    @Test("on a cassette each side takes what fits, and the rest is left over")
    func cassette() throws {
        let tape = Tape(lengths: [600, 700, 600, 900, 800, 300], on: .sides(seconds: 1800))
        #expect(tape.turnIndex == 2)
        #expect(tape.endIndex == 4)
        #expect(tape.length(of: .front) == 1300)
        #expect(tape.length(of: .back) == 1500)
        #expect(tape.leftOver == 1100)
        let back = try #require(tape.position(song: 3, elapsed: 100))
        #expect(back == Tape.Position(side: .back, played: 700, left: 800))
    }

    @Test("a song that ends exactly with the side still fits")
    func exactFit() {
        let tape = Tape(lengths: [900, 900, 1800, 1], on: .sides(seconds: 1800))
        #expect(tape.turnIndex == 2)
        #expect(tape.endIndex == 3)
    }

    @Test("a song longer than a side gets one to itself")
    func longSong() {
        let tape = Tape(lengths: [4000, 100, 3000, 50], on: .sides(seconds: 1800))
        #expect(tape.turnIndex == 1)
        #expect(tape.endIndex == 2)
        #expect(Tape(lengths: [100, 4000, 50], on: .sides(seconds: 1800)).endIndex == 2)
    }

    @Test("a short list leaves the back empty")
    func emptyBack() {
        let tape = Tape(lengths: [100, 100], on: .sides(seconds: 1800))
        #expect(!tape.hasBack)
        #expect(tape.length(of: .back) == 0)
        #expect(tape.leftOver == 0)
        #expect(Tape(lengths: [], on: .sides(seconds: 1800)).endIndex == 0)
    }

    @Test("without a length all of it is on one side, however long a song is")
    func oneSide() throws {
        let tape = Tape(lengths: [6300, 200, 300])
        #expect(!tape.hasBack)
        #expect(tape.endIndex == 3)
        #expect(tape.length(of: .front) == 6800)
        #expect(tape.leftOver == 0)
        #expect(tape.firstSong(afterTurningFrom: .front) == nil)
        let last = try #require(tape.position(song: 2, elapsed: 100))
        #expect(last == Tape.Position(side: .front, played: 6600, left: 200))
    }
}
