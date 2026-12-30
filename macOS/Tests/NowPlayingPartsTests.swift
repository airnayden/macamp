import AppKit
import DesignSystem
import Lyrics
@testable import MacAMP
import Services
import Testing
import ViewModels

/// What the cassette deck and the karaoke stage say, worked out without a screen.
@MainActor
@Suite("NowPlayingPartsTests")
struct NowPlayingPartsTests {
    private static let songs = (1 ... 4).map {
        TrackRef(filePath: "/music/\($0).flac", title: "Song \($0)", artist: "Band", duration: 100)
    }

    private static let list = DeckModel.List(tapeID: "album.7", title: "Kitchen", label: nil, cassette: .halves)

    // MARK: The deck

    @Test("a playlist without a cassette is a tape with one side, which cannot be turned over")
    func playlist() {
        let list = DeckModel.List(tapeID: "playlist.7", title: "Drive", label: nil, cassette: .oneSide)
        let content = DeckModel.content(track: Self.songs[2], list: list) { Self.songs }

        #expect(content.side == .front)
        #expect(content.tape?.firstSong(afterTurningFrom: .front) == nil)
        #expect(content.played(elapsed: 50, duration: 100) == 0.625)
    }

    @Test("an album is a tape with two sides")
    func album() {
        let content = DeckModel.content(track: Self.songs[2], list: Self.list) { Self.songs }

        #expect(content.title == "Kitchen")
        #expect(content.detail == "Song 3")
        #expect(content.side == .back)
        #expect(content.tape?.turnIndex == 2)
        #expect(content.played(elapsed: 50, duration: 100) == 0.25)
    }

    @Test("the tape stays the same one from song to song")
    func sameTape() {
        let first = DeckModel.content(track: Self.songs[0], list: Self.list) { Self.songs }
        let last = DeckModel.content(track: Self.songs[3], list: Self.list) { Self.songs }

        #expect(first.tapeID == last.tapeID)
        #expect(first.side != last.side)
    }

    @Test("a song on its own is no tape")
    func singleSong() {
        let content = DeckModel.content(track: Self.songs[0], list: nil) {
            Issue.record("there is no list to ask for")
            return []
        }

        #expect(content.tape == nil)
        #expect(content.title == "Song 1")
        #expect(content.detail == "Band")
        #expect(content.side == .front)
        #expect(content.played(elapsed: 25, duration: 100) == 0.25)
        #expect(content.played(elapsed: 25, duration: 0) == 0)
    }

    @Test("a queued song from outside the playlist shows itself")
    func queuedSong() {
        let guest = TrackRef(filePath: "/music/Guest.flac")
        let content = DeckModel.content(track: guest, list: Self.list) { Self.songs }

        #expect(content.tape == nil)
        #expect(content.title == "Guest")
    }

    // MARK: Karaoke

    private static let words = [
        LyricLine(time: 1, text: "One two", words: [TimedWord(time: 1, text: "One "), TimedWord(time: 2, text: "two")]),
        LyricLine(time: 5, text: ""),
        LyricLine(time: 9, text: "Three"),
    ]

    @Test("before the first line comes, it already waits in the middle")
    func karaokeWaits() {
        let shown = KaraokeLines(lines: Self.words, active: nil)

        #expect(shown.before == nil)
        #expect(shown.current?.text == "One two")
        #expect(shown.after?.text == "Three")
    }

    @Test("a pause takes its turn, but is never announced")
    func karaokePause() {
        let pause = KaraokeLines(lines: Self.words, active: 1)
        #expect(pause.before?.text == "One two")
        #expect(pause.current?.text == "♪")
        #expect(pause.after?.text == "Three")

        let last = KaraokeLines(lines: Self.words, active: 2)
        #expect(last.before?.text == "One two")
        #expect(last.after == nil)
    }

    @Test("the line fills word by word")
    func karaokeWords() throws {
        let line = try #require(KaraokeLines(lines: Self.words, active: 0).current)

        #expect(try #require(line.split(at: nil)) == ("", "One two"))
        #expect(try #require(line.split(at: 0)) == ("One ", "two"))
        #expect(try #require(line.split(at: 1)) == ("One two", ""))
        #expect(KaraokeLines(lines: Self.words, active: 2).current?.split(at: 0) == nil)
    }

    @Test("no lyrics, no lines")
    func karaokeEmpty() {
        let shown = KaraokeLines(lines: [], active: nil)
        #expect(shown.current == nil)
        #expect(shown.after == nil)
    }

    // MARK: Night drive

    @Test(
        "every time of night has its picture, with lights that add light",
        arguments: NightScene.allCases,
        HiFiLook.allCases
    )
    func nightPicture(scene: NightScene, look: HiFiLook) throws {
        let name = look == .tube ? "SplashTube" : "Splash"
        let artwork = try #require(NSImage(named: name)?.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let picture = try #require(NightPicture.make(artwork: artwork, scene: scene, glow: .macAMP, look: look))

        #expect(picture.base.width == Int(NightPicture.size.width))
        #expect(picture.lit.height == Int(NightPicture.size.height))
        #expect(picture.tails.count == NightPicture.tailFrames.count)
        #expect(try brightness(picture.lit) > brightness(picture.base))
    }

    @Test("the lit windows stand inside the picture")
    func towers() {
        let whole = CGRect(origin: .zero, size: NightPicture.size)
        for tower in NightPicture.towers {
            #expect(whole.contains(tower.frame))
            #expect(tower.rows > 0)
            #expect(NightPicture.windows(of: tower) != nil)
        }
    }

    /// The mean of the picture shrunk to one pixel.
    private func brightness(_ image: CGImage) throws -> Int {
        let context = try #require(LayerDrawing.bitmap(width: 1, height: 1))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let pixel = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return Int(pixel[0]) + Int(pixel[1]) + Int(pixel[2])
    }
}
