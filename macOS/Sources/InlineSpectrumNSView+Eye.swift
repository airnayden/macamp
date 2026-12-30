// The magic eye: the green tuning indicator of old radios, in place of the spectrum in the
// tube look. Its shadow is wide open in silence and closes as the music gets louder.
import AppKit
import DesignSystem
import SwiftUI

extension InlineSpectrumNSView {
    func drawEye(_ context: CGContext) {
        let loudness = min(1, max(0, (bars.max() ?? 2) - 2) / 26)
        MagicEyePicture.draw(in: context, bounds: bounds, loudness: loudness, isLit: isActive)
    }
}

/// The eye in its brass ring.
struct MagicEye: View {
    let size: CGFloat

    var body: some View {
        InlineSpectrumHost(isEye: true)
            .frame(width: size - 12, height: size - 12)
            .clipShape(Circle())
            .padding(6)
            .background {
                Circle()
                    .fill(LinearGradient(stops: Brass.turned, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .black.opacity(0.6), radius: 4, y: 2)
            }
            .background {
                Circle().fill(ColorValue(hex: 0x4FE0A8, opacity: 0.25).color).blur(radius: 10)
            }
    }
}
