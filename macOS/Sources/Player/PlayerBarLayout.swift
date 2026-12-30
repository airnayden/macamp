// PlayerBarLayout — how the player bar spends its width.
//
// Plain numbers with no view in them, so the promise the bar makes — every control
// stays, only the lettering and the spare room go — is checked by a test at every
// window width instead of by eye.
import CoreGraphics
import DesignSystem

/// The bar's measurements for one window width.
struct PlayerBarLayout: Equatable {
    enum Tier { case compact, medium, wide }

    static let height: CGFloat = 118
    static let padding: CGFloat = 10
    static let profileSize: CGFloat = 36

    static var contentHeight: CGFloat {
        height - padding * 2
    }

    let width: CGFloat
    let showsProfile: Bool
    let look: HiFiLook

    init(width: CGFloat, showsProfile: Bool = false, look: HiFiLook = .neon) {
        self.width = width
        self.showsProfile = showsProfile
        self.look = look
    }

    var tier: Tier {
        if width < 1100 { return .compact }
        return width < 1320 ? .medium : .wide
    }

    var isCompact: Bool {
        tier == .compact
    }

    /// The walnut at both ends of the tube look's bar. The others have none.
    var cheekWidth: CGFloat {
        guard look == .tube else { return 0 }
        return byTier(10, 18, 24)
    }

    var edgePadding: CGFloat {
        look == .tube ? cheekWidth + byTier(8, 12, 16) : byTier(14, 18, 24)
    }

    var gap: CGFloat {
        byTier(12, 18, 24)
    }

    // MARK: Previous, play, next

    var transportWidth: CGFloat {
        byTier(148, 184, 216)
    }

    var transportHeight: CGFloat {
        byTier(56, 62, 66)
    }

    // MARK: Shuffle, repeat, karaoke, sound, and the volume below them

    /// The longer its slider, the finer it can be set, so it is as wide as the keys above it.
    var extrasWidth: CGFloat {
        byTier(184, 220, 252)
    }

    static let extrasHeight: CGFloat = 42

    // MARK: The song and the display

    /// The black glass the song stands on ends beside it. The tube look has no such glass.
    var glassPadding: CGFloat {
        look == .tube ? 0 : 11
    }

    /// Between the song and the clock.
    var songGap: CGFloat {
        byTier(12, 16, 22)
    }

    var coverSize: CGFloat {
        isCompact ? 54 : 76
    }

    var songWidth: CGFloat {
        byTier(186, 236, 292)
    }

    /// What is left for the song and the display once every control has its place.
    var glassWidth: CGFloat {
        let profile = showsProfile ? Self.profileSize + gap : 0
        return max(0, width - edgePadding * 2 - transportWidth - extrasWidth - gap * 2 - profile)
    }

    /// What of it is the clock's and the wave's.
    var displayWidth: CGFloat {
        max(0, glassWidth - glassPadding * 2 - songWidth - songGap)
    }

    private func byTier(_ compact: CGFloat, _ medium: CGFloat, _ wide: CGFloat) -> CGFloat {
        switch tier {
        case .compact: compact
        case .medium: medium
        case .wide: wide
        }
    }
}

/// How the clock, the wave and what stands beside them divide the width they were given.
struct PlayerDisplayLayout: Equatable {
    static let spectrumHeight: CGFloat = 36
    /// Below this the wave stops being something one can aim at.
    static let narrowestWave: CGFloat = 130
    /// The spectrum is a guest on the display: it may not squeeze the wave below this.
    static let narrowestWaveBesideSpectrum: CGFloat = 170

    let gap: CGFloat
    let clockSize: CGFloat
    let clockWidth: CGFloat
    let remainingSize: CGFloat
    /// Nothing where the time left is printed on the dial, under the wave.
    let remainingWidth: CGFloat
    let showsRemaining: Bool
    let spectrumWidth: CGFloat
    let showsSpectrum: Bool
    /// The rim of the lit dial around the wave, on either side of it.
    let dialPadding: CGFloat
    let waveWidth: CGFloat
    /// The tube look's clock: how large each number tube is.
    let digits: NumberTubeSize

    /// - Parameter duration: picks the clock's width, so the wave does not shift when a
    ///   song passes ten minutes or an hour.
    init(width: CGFloat, isCompact: Bool, duration: Double, wantsSpectrum: Bool, look: HiFiLook = .neon) {
        let length = duration < 599.5 ? 0 : duration < 3599.5 ? 1 : duration < 35999.5 ? 2 : 3
        remainingSize = isCompact ? 14 : 16
        switch look {
        case .neon:
            gap = isCompact ? 12 : 16
            clockSize = isCompact ? 20 : 30
            clockWidth = (isCompact ? [44, 54, 72, 84] : [67, 81, 106, 125])[length]
            spectrumWidth = 64
            dialPadding = 0
            digits = NumberTubeSize(width: 0)
            remainingWidth = (isCompact ? [42, 44, 56, 64] : [50, 50, 64, 74])[length]
        case .tube:
            gap = isCompact ? 12 : 16
            // An hour takes five tubes and more, so they are smaller ones.
            let size: CGFloat = switch length {
            case 3 where isCompact: 14
            case 2...: 18
            default: isCompact || width < 340 ? 22 : 34
            }
            digits = NumberTubeSize(width: size)
            clockSize = 0
            clockWidth = digits.width(ofDigits: 3 + length, colons: length > 1 ? 2 : 1)
            spectrumWidth = 74
            dialPadding = isCompact ? 9 : 15
            remainingWidth = 0
        }

        let withoutRemaining = width - clockWidth - gap - dialPadding * 2
        let withRemaining = look == .tube ? withoutRemaining : withoutRemaining - remainingWidth - gap
        showsRemaining = withRemaining >= Self.narrowestWave
        let wave = showsRemaining ? withRemaining : withoutRemaining
        let besideSpectrum = wave - spectrumWidth - gap
        showsSpectrum = wantsSpectrum && showsRemaining && besideSpectrum >= Self.narrowestWaveBesideSpectrum
        waveWidth = max(0, showsSpectrum ? besideSpectrum : wave)
    }
}

/// One of the glass tubes that each show a figure of the clock.
struct NumberTubeSize: Equatable {
    static let spacing: CGFloat = 2

    let width: CGFloat

    var height: CGFloat {
        width * 2.3
    }

    var colonWidth: CGFloat {
        (width * 0.3).rounded()
    }

    func width(ofDigits digits: Int, colons: Int) -> CGFloat {
        CGFloat(digits) * width + CGFloat(colons) * colonWidth + CGFloat(digits + colons - 1) * Self.spacing
    }
}
