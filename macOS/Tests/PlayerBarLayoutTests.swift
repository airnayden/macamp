import DesignSystem
import Foundation
@testable import MacAMP
import SwiftUI
import Testing
import ViewModels

/// The bar keeps every control at every window width the app allows, and the wave stays
/// wide enough to aim at.
@Suite("PlayerBarLayoutTests")
struct PlayerBarLayoutTests {
    /// The window's own minimum is 880.
    static let widths: [CGFloat] = [880, 1000, 1099, 1100, 1180, 1319, 1320, 1440, 1920, 2560]

    @Test("everything fits, with room for the wave", arguments: widths, HiFiLook.allCases)
    func fits(width: CGFloat, look: HiFiLook) {
        for showsProfile in [false, true] {
            let layout = PlayerBarLayout(width: width, showsProfile: showsProfile, look: look)
            for duration in [0.0, 241, 742, 4300, 40000] {
                for wantsSpectrum in [false, true] {
                    let display = PlayerDisplayLayout(
                        width: layout.displayWidth,
                        isCompact: layout.isCompact,
                        duration: duration,
                        wantsSpectrum: wantsSpectrum,
                        look: look
                    )
                    let what = "\(look), \(width) pt, \(duration) s, listeners \(showsProfile)"
                    // An hour in number tubes is the one clock that takes a little more.
                    #expect(display.waveWidth >= (look == .tube ? 90 : 118), "\(what)")
                    #expect(spent(display) <= layout.displayWidth + 0.5, "\(what)")
                }
            }
        }
    }

    private func spent(_ display: PlayerDisplayLayout) -> CGFloat {
        var total = display.clockWidth + display.gap + display.waveWidth + display.dialPadding * 2
        if display.showsRemaining, display.remainingWidth > 0 { total += display.gap + display.remainingWidth }
        if display.showsSpectrum { total += display.gap + display.spectrumWidth }
        return total
    }

    @Test("the keys, the song and the display add up to the window")
    func addsUp() {
        for look in HiFiLook.allCases {
            for width in Self.widths {
                let layout = PlayerBarLayout(width: width, look: look)
                let display = layout.songWidth + layout.songGap + layout.displayWidth + layout.glassPadding * 2
                let keys = layout.transportWidth + layout.extrasWidth + layout.gap * 2 + layout.edgePadding * 2
                #expect(abs(display + keys - width) < 0.5, "\(look), \(width) pt")
            }
        }
    }

    @Test("a number tube is never higher than the bar's content")
    func numberTubes() {
        for width in Self.widths {
            let layout = PlayerBarLayout(width: width, look: .tube)
            for duration in [241.0, 4300, 40000] {
                let digits = PlayerDisplayLayout(
                    width: layout.displayWidth, isCompact: layout.isCompact,
                    duration: duration, wantsSpectrum: true, look: .tube
                ).digits
                #expect(digits.height <= PlayerBarLayout.contentHeight)
                #expect(digits.width >= 14)
            }
        }
    }

    @Test("a wider window never makes the display narrower inside one tier")
    func growsWithTheWindow() {
        for tier in [880 ... 1099, 1100 ... 1319, 1320 ... 2000] {
            let widths = tier.map { PlayerBarLayout(width: CGFloat($0)).displayWidth }
            #expect(zip(widths, widths.dropFirst()).allSatisfy { $0 < $1 })
        }
    }

    @Test("the spectrum is there on a usual window and steps aside on the smallest")
    func spectrumStepsAside() {
        #expect(display(at: 1440).showsSpectrum)
        #expect(display(at: 1180).showsSpectrum)
        #expect(!display(at: 880).showsSpectrum)
        #expect(!display(at: 1440, wantsSpectrum: false).showsSpectrum)
    }

    @Test("the clock's room depends on the song, never on the moment")
    func clockRoom() {
        #expect(display(at: 1440, duration: 200).clockWidth < display(at: 1440, duration: 700).clockWidth)
        #expect(display(at: 1440, duration: 700).clockWidth < display(at: 1440, duration: 4000).clockWidth)
        // Rounds to 10:00 on the clock, so it already needs the fifth character.
        #expect(display(at: 1440, duration: 599.6).clockWidth == display(at: 1440, duration: 700).clockWidth)
    }

    private func display(
        at width: CGFloat,
        duration: Double = 241,
        wantsSpectrum: Bool = true
    ) -> PlayerDisplayLayout {
        let layout = PlayerBarLayout(width: width)
        return PlayerDisplayLayout(
            width: layout.displayWidth,
            isCompact: layout.isCompact,
            duration: duration,
            wantsSpectrum: wantsSpectrum
        )
    }
}

/// The format line says the one number each kind of file is judged by.
@Suite("PlayerBarFormatTests")
struct PlayerBarFormatTests {
    @Test("sample rate for lossless, bitrate for the rest")
    func quality() {
        #expect(PlayerBarFormat.text(filePath: "/a.flac", bitrate: 480_000, sampleRate: 96000) == "FLAC, 96 kHz")
        #expect(PlayerBarFormat.text(filePath: "/a.wav", bitrate: 1_411_000, sampleRate: 44100) == "WAV, 44.1 kHz")
        #expect(PlayerBarFormat.text(filePath: "/a.mp3", bitrate: 320_000, sampleRate: 44100) == "MP3, 320 kbps")
    }

    @Test("m4a is read by its bitrate, because it holds both kinds")
    func appleContainer() {
        #expect(PlayerBarFormat.text(filePath: "/a.m4a", bitrate: 256_000, sampleRate: 44100) == "M4A, 256 kbps")
        #expect(PlayerBarFormat.text(filePath: "/a.m4a", bitrate: 900_000, sampleRate: 48000) == "M4A, 48 kHz")
    }

    @Test("says only what is known")
    func missingFigures() {
        #expect(PlayerBarFormat.text(filePath: "/a.opus", bitrate: nil, sampleRate: 48000) == "OPUS, 48 kHz")
        #expect(PlayerBarFormat.text(filePath: "/a.mod", bitrate: nil, sampleRate: nil) == "MOD")
        #expect(PlayerBarFormat.text(filePath: "/noextension", bitrate: nil, sampleRate: nil).isEmpty)
        #expect(PlayerBarFormat.text(filePath: "/a.mp3", bitrate: 0, sampleRate: 0) == "MP3")
    }
}

/// One table drives both karaoke buttons.
@Suite("KaraokeButtonSpecTests")
struct KaraokeButtonSpecTests {
    @Test("no button while karaoke is off")
    func hidden() {
        #expect(KaraokeButtonSpec(state: .hidden, onToggle: {}, onRender: {}) == nil)
    }

    @Test("each state has its own identifier and lamp")
    func states() throws {
        try check(.disabled(reason: .modelNotBundled), is: "disabled", lamp: .off, isEnabled: false)
        try check(.renderable, is: "renderable", lamp: .off)
        try check(.preparing(0.4), is: "preparing", lamp: .preparing)
        try check(.ready, is: "ready", lamp: .ready)
        try check(.active, is: "active", lamp: .active)
    }

    private func check(
        _ state: KaraokeButtonState,
        is name: String,
        lamp: KaraokeButtonSpec.Lamp,
        isEnabled: Bool = true
    ) throws {
        let spec = try #require(KaraokeButtonSpec(state: state, onToggle: {}, onRender: {}))
        #expect(spec.identifier == "player.karaokeButton.\(name)")
        #expect(spec.lamp == lamp)
        #expect(spec.isEnabled == isEnabled)
    }

    @Test("a press makes the instrumental only when there is none yet")
    func actions() throws {
        for (state, rendered) in [(KaraokeButtonState.renderable, true), (.ready, false), (.active, false)] {
            var pressed: [Bool] = []
            let spec = try #require(KaraokeButtonSpec(
                state: state,
                onToggle: { pressed.append(false) },
                onRender: { pressed.append(true) }
            ))
            spec.action()
            #expect(pressed == [rendered])
        }
    }
}
