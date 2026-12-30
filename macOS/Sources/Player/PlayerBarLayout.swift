// PlayerBarLayout — how the player bar spends its width.
//
// Plain numbers with no view in them, so the promise the bar makes — every control
// stays, only the lettering and the spare room go — is checked by a test at every
// window width instead of by eye.
import CoreGraphics

/// The bar's measurements for one window width.
struct PlayerBarLayout: Equatable {
    enum Tier { case compact, medium, wide }

    static let height: CGFloat = 114
    static let topPadding: CGFloat = 12
    static let bottomPadding: CGFloat = 14
    static let keyGap: CGFloat = 7
    static let transportKeyHeight: CGFloat = 46
    static let extraKeyHeight: CGFloat = 38
    static let profileSize: CGFloat = 36

    static var contentHeight: CGFloat {
        height - topPadding - bottomPadding
    }

    let width: CGFloat
    let showsProfile: Bool

    init(width: CGFloat, showsProfile: Bool = false) {
        self.width = width
        self.showsProfile = showsProfile
    }

    var tier: Tier {
        if width < 1060 { return .compact }
        return width < 1320 ? .medium : .wide
    }

    var isCompact: Bool {
        tier == .compact
    }

    var edgePadding: CGFloat {
        tier == .wide ? 20 : 16
    }

    var gap: CGFloat {
        switch tier {
        case .compact: 10
        case .medium: 14
        case .wide: 20
        }
    }

    var coverSize: CGFloat {
        isCompact ? 54 : 80
    }

    var songWidth: CGFloat {
        switch tier {
        case .compact: 192
        case .medium: 248
        case .wide: 304
        }
    }

    var skipKeyWidth: CGFloat {
        isCompact ? 40 : 47
    }

    var playKeyWidth: CGFloat {
        isCompact ? 62 : 74
    }

    /// Karaoke and Sound carry their names only where there is room for them.
    var showsKeyNames: Bool {
        tier == .wide
    }

    var iconKeyWidth: CGFloat {
        isCompact ? 40 : 44
    }

    var namedKeyWidth: CGFloat {
        showsKeyNames ? 100 : iconKeyWidth
    }

    var extraKeysWidth: CGFloat {
        iconKeyWidth + Self.keyGap + namedKeyWidth
    }

    /// The longer its slider, the finer it can be set, so it takes some of the spare room,
    /// but leaves the spectrum its place on the display.
    var volumeWidth: CGFloat {
        switch tier {
        case .compact: min(112, 88 + (width - 880) * 0.2)
        case .medium: 112
        case .wide: min(156, 108 + (width - 1320) * 0.4)
        }
    }

    /// What is left for the display once every control has its place.
    var displayWidth: CGFloat {
        let keys = skipKeyWidth * 2 + playKeyWidth + Self.keyGap * 2
        let profile = showsProfile ? Self.profileSize + gap : 0
        let controls = songWidth + keys + extraKeysWidth + volumeWidth + gap * 4 + profile
        return max(0, width - edgePadding * 2 - controls)
    }
}

/// How the glass display divides the width it was given.
struct PlayerDisplayLayout: Equatable {
    static let spectrumWidth: CGFloat = 90
    static let spectrumHeight: CGFloat = 36
    /// Below this the wave stops being something one can aim at.
    static let narrowestWave: CGFloat = 130
    /// The spectrum is a guest on the display: it may not squeeze the wave below this.
    static let narrowestWaveBesideSpectrum: CGFloat = 170

    let padding: CGFloat
    let gap: CGFloat
    let clockSize: CGFloat
    let clockWidth: CGFloat
    let remainingSize: CGFloat
    let remainingWidth: CGFloat
    let showsRemaining: Bool
    let showsSpectrum: Bool
    let waveWidth: CGFloat

    /// - Parameter duration: picks the clock's width, so the wave does not shift when a
    ///   song passes ten minutes or an hour.
    init(width: CGFloat, isCompact: Bool, duration: Double, wantsSpectrum: Bool) {
        padding = isCompact ? 12 : 16
        gap = isCompact ? 12 : 18
        clockSize = isCompact ? 20 : 26
        remainingSize = isCompact ? 14 : 16
        let digits = duration < 599.5 ? 0 : duration < 3599.5 ? 1 : duration < 35999.5 ? 2 : 3
        clockWidth = (isCompact ? [44, 54, 72, 84] : [58, 70, 92, 108])[digits]
        remainingWidth = (isCompact ? [42, 44, 56, 64] : [50, 50, 64, 74])[digits]

        let withoutRemaining = width - padding * 2 - clockWidth - gap
        let withRemaining = withoutRemaining - remainingWidth - gap
        showsRemaining = withRemaining >= Self.narrowestWave
        let wave = showsRemaining ? withRemaining : withoutRemaining
        let besideSpectrum = wave - Self.spectrumWidth - gap
        showsSpectrum = wantsSpectrum && showsRemaining && besideSpectrum >= Self.narrowestWaveBesideSpectrum
        waveWidth = max(0, showsSpectrum ? besideSpectrum : wave)
    }
}
