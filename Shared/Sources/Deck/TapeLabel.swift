// TapeLabel — the three colours printed on a cassette.
import DesignSystem
import Foundation

/// The three colours of a cassette's paper label.
struct TapeLabel: Equatable {
    let band: ColorValue
    let stripe: ColorValue
    let shell: ColorValue

    static let all: [TapeLabel] = [
        TapeLabel(0xFF2E88, 0xFF9A4D, 0x14407A),
        TapeLabel(0x3ED0BC, 0xFF8F66, 0x1F6F6B),
        TapeLabel(0xFFD84F, 0x93A8BE, 0x2B323D),
        TapeLabel(0xFF6242, 0xFFC94A, 0x6B1B17),
        TapeLabel(0xF79DB4, 0x4CC38A, 0x1E6B48),
        TapeLabel(0x8E7BFF, 0x5FD8FF, 0x2C2470),
        TapeLabel(0xFF8A2B, 0xFFE0A3, 0x5A2A0C),
    ]

    private init(_ band: UInt32, _ stripe: UInt32, _ shell: UInt32) {
        self.band = ColorValue(hex: band)
        self.stripe = ColorValue(hex: stripe)
        self.shell = ColorValue(hex: shell)
    }

    /// A label printed in the colours of a cover, for an album or a single song.
    init(glow: CoverGlow) {
        band = glow.high
        stripe = glow.low
        shell = glow.high.mixed(with: ColorValue(hex: 0x0B0710), amount: 0.64)
    }

    static func label(forPlaylist id: Int64?) -> TapeLabel {
        all[Int((id ?? 0).magnitude % UInt64(all.count))]
    }
}
