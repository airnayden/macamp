// NowPlayingLayout — where the cassette deck and the panel beside it stand.
//
// Plain numbers with no view in them. The deck is as large as the window lets it be, up
// to a limit; in a low window it first gives up its two level meters and then gets
// narrower, so the tape, its keys and the panel stay whole at every size.
import CoreGraphics

struct NowPlayingLayout: Equatable {
    static let topBar: CGFloat = 66
    static let bottomGap: CGFloat = 20
    static let edge: CGFloat = 24

    static let deckWidths: ClosedRange<CGFloat> = 340 ... 590
    static let panelWidths: ClosedRange<CGFloat> = 300 ... 540
    /// What the two get before the rest is shared out.
    private static let deckShare: CGFloat = 440
    private static let panelShare: CGFloat = 340
    private static let panelHeight: CGFloat = 340

    /// The window, without the player bar.
    let size: CGSize
    let wantsMeters: Bool

    init(size: CGSize, wantsMeters: Bool = true) {
        self.size = size
        self.wantsMeters = wantsMeters
        let widths = Self.widths(size.width)
        let room = max(0, size.height - Self.topBar - Self.bottomGap)

        var deck = widths.deck
        var meters = wantsMeters
        if meters, Deck(width: deck, showsMeters: true).height > room {
            // A slightly narrower deck may still carry them; a much narrower one looks lost.
            let fitted = Deck.width(fitting: room, showsMeters: true)
            if fitted >= Self.deckShare { deck = fitted } else { meters = false }
        }
        if !meters {
            deck = min(deck, max(Self.deckWidths.lowerBound, Deck.width(fitting: room, showsMeters: false)))
        }
        self.deck = Deck(width: deck, showsMeters: meters)
        panelSize = CGSize(
            width: min(Self.panelWidths.upperBound, widths.panel + (widths.deck - deck)),
            height: min(room, max(self.deck.height, Self.panelHeight))
        )
    }

    let deck: Deck
    let panelSize: CGSize

    var gap: CGFloat {
        Self.gap(size.width)
    }

    /// Lyrics are set smaller in a small window.
    var lyricSize: CGFloat {
        size.width < 1180 ? 18 : 23
    }

    /// The deck's own measures, all of them following from its width.
    struct Deck: Equatable {
        static let padding: CGFloat = 20
        static let glassPadding = CGSize(width: 26, height: 18)
        static let lipHeight: CGFloat = 34
        static let lipGap: CGFloat = 14
        static let meterGap: CGFloat = 16

        let width: CGFloat
        let showsMeters: Bool

        var cassette: CGSize {
            let width = width - 2 * (Self.padding + Self.glassPadding.width)
            return CGSize(width: width, height: width * CassetteFace.size.height / CassetteFace.size.width)
        }

        var glassHeight: CGFloat {
            cassette.height + 2 * Self.glassPadding.height
        }

        var meters: CGSize {
            let width = (width - 2 * Self.padding - Self.meterGap) / 2
            return CGSize(width: width, height: width * VUDial.size.height / VUDial.size.width)
        }

        var height: CGFloat {
            2 * Self.padding + glassHeight + Self.lipGap + Self.lipHeight
                + (showsMeters ? Self.meterGap + meters.height : 0)
        }

        /// The widest deck no taller than `height`. Every part grows evenly with the width.
        static func width(fitting height: CGFloat, showsMeters: Bool) -> CGFloat {
            let small = Deck(width: 300, showsMeters: showsMeters)
            let large = Deck(width: 500, showsMeters: showsMeters)
            let slope = (large.height - small.height) / (large.width - small.width)
            return small.width + (height - small.height) / slope
        }
    }

    /// The tube look's amplifier and the panel beside it.
    struct AmplifierPlan: Equatable {
        let width: CGFloat
        let panelSize: CGSize
        let gap: CGFloat

        /// - Parameter size: the window, without the player bar.
        init(size: CGSize) {
            gap = NowPlayingLayout.gap(size.width)
            let room = max(0, size.height - topBar - bottomGap)
            let free = max(0, size.width - 2 * edge - gap)
            let panel = min(480, max(panelWidths.lowerBound, free * 0.36))
            let shape = Amplifier.size
            width = max(0, min(free - panel, room * shape.width / shape.height, 1080))
            panelSize = CGSize(
                width: min(panelWidths.upperBound, free - width),
                height: min(room, max(width * shape.height / shape.width, 620))
            )
        }
    }

    private static func gap(_ width: CGFloat) -> CGFloat {
        width < 980 ? 24 : 30
    }

    private static func widths(_ width: CGFloat) -> (deck: CGFloat, panel: CGFloat) {
        let free = max(0, width - 2 * edge - gap(width))
        let spare = free - deckShare - panelShare
        guard spare >= 0 else {
            let panel = max(panelWidths.lowerBound, free * panelShare / (deckShare + panelShare))
            return (max(deckWidths.lowerBound, free - panel), panel)
        }
        let deck = min(deckWidths.upperBound, deckShare + spare / 2)
        return (deck, min(panelWidths.upperBound, free - deck))
    }
}
