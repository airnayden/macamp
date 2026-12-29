import CoreGraphics
@testable import MacAMP
import Testing

/// The cassette deck and the panel beside it fit every window the app allows.
@Suite("NowPlayingLayoutTests")
struct NowPlayingLayoutTests {
    /// The window's own minimum is 880 by 560, of which the player bar takes 114.
    static let sizes = [880, 960, 1059, 1180, 1440, 1920, 2560].flatMap { width in
        [446, 500, 600, 752, 900, 1300].map { CGSize(width: width, height: $0) }
    }

    @Test("both fit, at a size that can be used", arguments: sizes, [false, true])
    func fits(size: CGSize, wantsMeters: Bool) {
        let layout = NowPlayingLayout(size: size, wantsMeters: wantsMeters)
        let room = size.height - NowPlayingLayout.topBar - NowPlayingLayout.bottomGap

        #expect(layout.deck.height <= room + 0.5)
        #expect(layout.panelSize.height <= room + 0.5)
        #expect(layout.deck.width + layout.gap + layout.panelSize.width <= size.width - 2 * NowPlayingLayout.edge + 0.5)
        #expect(layout.deck.width >= NowPlayingLayout.deckWidths.lowerBound)
        #expect(layout.panelSize.width >= NowPlayingLayout.panelWidths.lowerBound)
        #expect(layout.panelSize.width <= NowPlayingLayout.panelWidths.upperBound)
        #expect(layout.panelSize.height >= min(room, 340))
    }

    @Test("the level meters go when the window is low, or when they are not wanted")
    func meters() {
        #expect(NowPlayingLayout(size: CGSize(width: 1440, height: 786)).deck.showsMeters)
        #expect(!NowPlayingLayout(size: CGSize(width: 880, height: 446)).deck.showsMeters)
        #expect(!NowPlayingLayout(size: CGSize(width: 1440, height: 786), wantsMeters: false).deck.showsMeters)
    }

    @Test("a taller window never makes the deck narrower while the meters are out")
    func growsWithTheWindow() {
        let widths = stride(from: 446.0, through: 1000, by: 20).map {
            NowPlayingLayout(size: CGSize(width: 1440, height: $0), wantsMeters: false).deck.width
        }
        #expect(widths == widths.sorted())
    }

    @Test("the widest deck that fits a height really has that height")
    func fitting() {
        for meters in [false, true] {
            let width = NowPlayingLayout.Deck.width(fitting: 500, showsMeters: meters)
            #expect(abs(NowPlayingLayout.Deck(width: width, showsMeters: meters).height - 500) < 0.01)
        }
    }
}

@Suite("BalancedLinesTests")
struct BalancedLinesTests {
    /// Stands in for text: words of these widths, set in lines 50 high.
    private func height(of words: [CGFloat], in width: CGFloat) -> CGFloat {
        var lines = 1
        var used: CGFloat = 0
        for word in words {
            if used > 0, used + word > width {
                lines += 1
                used = 0
            }
            used += word
        }
        return CGFloat(lines) * 50
    }

    @Test("a lone last word gets company")
    func balances() {
        let words = [CGFloat](repeating: 100, count: 6)
        let width = BalancedLines.width(widest: 520, twoLines: 110) { height(of: words, in: $0) }

        #expect(width >= 300)
        #expect(width <= 306)
        #expect(height(of: words, in: width) == 100)
    }

    @Test("a line that fits stays one line")
    func oneLine() {
        let words: [CGFloat] = [100, 100, 100]
        let width = BalancedLines.width(widest: 520, twoLines: 110) { height(of: words, in: $0) }

        #expect(height(of: words, in: width) == 50)
    }

    @Test("more than two lines are left alone")
    func manyLines() {
        let words = [CGFloat](repeating: 100, count: 14)
        #expect(BalancedLines.width(widest: 520, twoLines: 110) { height(of: words, in: $0) } == 520)
    }
}
