// The lamp colours taken from a cover: they must follow the cover, and stay readable
// whatever the cover is.
@testable import DesignSystem
import SwiftUI
import Testing

struct CoverCase: CustomStringConvertible {
    let name: String
    let colours: [(color: ColorValue, count: Int)]

    var description: String {
        name
    }

    init(_ name: String, _ colours: [(UInt32, Int)]) {
        self.name = name
        self.colours = colours.map { (color: ColorValue(hex: $0.0), count: $0.1) }
    }

    var glow: CoverGlow {
        ThemeExtractor.glow(from: colours, samples: colours.reduce(0) { $0 + $1.count })
    }
}

private let covers: [CoverCase] = [
    CoverCase("navy with an orange sun", [(0x14407A, 1500), (0xFF8A3C, 300), (0xF6EDE0, 200)]),
    CoverCase("pure blue", [(0x0000FF, 1000)]),
    CoverCase("dark red", [(0x6B1B17, 900), (0x100808, 900)]),
    CoverCase("forest green", [(0x1E6B48, 1000), (0xFFFFFF, 400)]),
    CoverCase("pale pink", [(0xF5B5C4, 1000)]),
    CoverCase("yellow and black", [(0xFFD84F, 700), (0x101010, 900)]),
    CoverCase("violet and teal", [(0x5A2FA0, 800), (0x159A8C, 500)]),
    CoverCase("brown", [(0x4A3220, 1400)]),
]

@Suite("CoverGlowTests")
struct CoverGlowTests {
    private let hifi = HiFiColors.standard

    @Test("two clearly different colours light the two lamps")
    func takesTwoColours() {
        let glow = covers[0].glow
        #expect(glow.high.blue > glow.high.red, "blue covers most of the picture")
        #expect(glow.low.red > glow.low.blue, "the orange sun is the second colour")
    }

    @Test("a cover of one colour keeps its hue and pales the second lamp")
    func singleColour() {
        let glow = covers[3].glow
        #expect(glow.high.green > glow.high.red)
        #expect(glow.low.green > glow.low.red)
        #expect(glow.low.luminance > glow.high.luminance)
    }

    @Test("a cover without colour falls back to MacAMP's neon", arguments: [
        CoverCase("black and white", [(0x000000, 900), (0xFFFFFF, 900)]),
        CoverCase("greys", [(0x808080, 900), (0x404040, 900), (0xC8C8C8, 200)]),
        CoverCase("a stray coloured pixel", [(0x202020, 1995), (0xFF0000, 5)]),
        CoverCase("nothing", []),
    ])
    func colourless(cover: CoverCase) {
        #expect(cover.glow == .macAMP)
    }

    @Test("the clock is readable on the glass", arguments: covers)
    func clockContrast(cover: CoverCase) {
        #expect(cover.glow.clock.contrast(against: hifi.glass) >= 4.5)
    }

    @Test("the play key's glyph is readable on the lit key", arguments: covers)
    func playKeyContrast(cover: CoverCase) {
        #expect(hifi.liveInk.contrast(against: cover.glow.high) >= 4.5)
    }

    @Test("a lit glyph is readable on a metal key, black and silver", arguments: covers)
    func litGlyphContrast(cover: CoverCase) {
        #expect(cover.glow.glyph(for: .dark).contrast(against: hifi.keyTop.dark) >= 4.5)
        #expect(cover.glow.glyph(for: .light).contrast(against: hifi.keyBottom.light) >= 4.5)
    }

    @Test("lettering is readable on the metal, black and silver")
    func metalLettering() {
        for role in [hifi.text, hifi.textSoft, hifi.gold] {
            #expect(role.dark.contrast(against: hifi.metalTop.dark) >= 4.5)
            #expect(role.light.contrast(against: hifi.metalBottom.light) >= 4.5)
        }
        #expect(hifi.text.light.contrast(against: hifi.keyBottom.light) >= 4.5)
        #expect(hifi.textSoft.dark.contrast(against: hifi.glass) >= 4.5)
    }

    @Test("the extractor hands the glow on, the same one every time")
    func extractorCarriesGlow() async throws {
        let data = try ThemeExtractorTests.fixtureData()
        let theme = await ThemeExtractor().theme(from: data)
        let again = await ThemeExtractor().theme(from: data)
        #expect(theme.glow != .macAMP)
        #expect(theme.glow.high.red > theme.glow.high.green, "the fixture is crimson")
        #expect(theme.glow == again.glow)
    }

    @Test("a file that is not a picture lights MacAMP's own colours")
    func garbage() async {
        let theme = await ThemeExtractor().theme(from: Data([0, 1, 2]))
        #expect(theme.glow == .macAMP)
    }
}
