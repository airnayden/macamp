// BalancedLines — breaks a line of lyrics where a singer would like it.
//
// Text fills its first line and leaves what is over for the second, often a single word.
// This gives it the narrowest width at which it needs no more lines, so two lines come
// out about equally long.
import SwiftUI

struct BalancedLines: Layout {
    /// The height of this many lines. Anything taller is left as it is: there the text may
    /// already be cut to fit, and a narrower one would only be cut further.
    let twoLines: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let words = subviews.first else { return .zero }
        let whole = words.sizeThatFits(proposal)
        return CGSize(width: proposal.width ?? whole.width, height: whole.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard let words = subviews.first else { return }
        // Measured with all the height in the world: short of height, text gets smaller
        // instead of taller.
        let width = Self.width(widest: bounds.width, twoLines: twoLines) { width in
            words.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        words.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: width, height: width < bounds.width ? nil : bounds.height)
        )
    }

    /// The narrowest width, to within a few points, that is no taller than the widest.
    static func width(widest: CGFloat, twoLines: CGFloat, height: (CGFloat) -> CGFloat) -> CGFloat {
        let wanted = height(widest)
        guard widest > 0, wanted <= twoLines else { return widest }
        var narrow = widest * 0.45
        var wide = widest
        while wide - narrow > 6 {
            let middle = (narrow + wide) / 2
            if height(middle) > wanted { narrow = middle } else { wide = middle }
        }
        return wide
    }
}
