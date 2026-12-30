import CoreGraphics
@testable import MacAMP
import Testing

/// The cassette deck and the panel beside it fit every window the app allows.
@Suite("NowPlayingLayoutTests")
struct NowPlayingLayoutTests {
    /// The window's own minimum is 880 by 560, of which the player bar takes 118.
    static let sizes = [880, 960, 1059, 1180, 1440, 1920, 2560].flatMap { width in
        [442, 500, 600, 752, 900, 1300].map { CGSize(width: width, height: $0) }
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

    @Test("the amplifier and its panel both fit", arguments: sizes)
    func amplifier(size: CGSize) {
        let plan = NowPlayingLayout.AmplifierPlan(size: size)
        let room = size.height - NowPlayingLayout.topBar - NowPlayingLayout.bottomGap
        let height = plan.width * Amplifier.size.height / Amplifier.size.width

        #expect(height <= room + 0.5)
        #expect(plan.panelSize.height <= room + 0.5)
        #expect(plan.width + plan.gap + plan.panelSize.width <= size.width - 2 * NowPlayingLayout.edge + 0.5)
        #expect(plan.width >= 480)
        #expect(plan.panelSize.width >= NowPlayingLayout.panelWidths.lowerBound)
        #expect(plan.panelSize.width <= NowPlayingLayout.panelWidths.upperBound)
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

/// The wires in the amplifier's tubes: slow, and never quite dark while a song plays.
@Suite("TubeHeatTests")
struct TubeHeatTests {
    private func heat(after seconds: Double, of spectrum: [Float]?, from start: TubeHeat = TubeHeat()) -> TubeHeat {
        var heat = start
        for _ in 0 ..< Int(seconds * 30) {
            heat.step(spectrum: spectrum, elapsed: 1.0 / 30)
        }
        return heat
    }

    @Test("each large tube follows its own quarter, the small one all of it")
    func quarters() {
        let heat = heat(after: 4, of: [1, 1, 0, 0, 0, 0, 0, 0])
        #expect(heat.values[0] > 0.99)
        #expect(heat.values[1 ... 3].allSatisfy { abs($0 - 0.45) < 0.01 })
        #expect(heat.values[4] > 0.99)
    }

    @Test("they take a moment to warm up and longer to go out")
    func slow() {
        let warm = heat(after: 4, of: [])
        #expect(heat(after: 0.1, of: []).values[0] < 0.6)
        #expect(warm.values.allSatisfy { abs($0 - 0.85) < 0.01 })
        #expect(heat(after: 1, of: nil, from: warm).values[0] > 0.3)
        #expect(!heat(after: 1, of: nil, from: warm).isOut)
        #expect(heat(after: 8, of: nil, from: warm).isOut)
    }

    @Test("a broken figure or a long gap does no harm")
    func hostile() {
        var heat = TubeHeat()
        heat.step(spectrum: [.nan, .infinity, 9, -4], elapsed: 1000)
        heat.step(spectrum: [1, 1, 1, 1], elapsed: .nan)
        #expect(heat.values.allSatisfy { (0 ... 1).contains($0) })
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
