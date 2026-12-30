import SwiftUI

/// Places its children side by side over all the width there is, as equally wide as their
/// words allow.
///
/// Three keys of the same width look calm, but cut off the one long word while the short ones
/// beside it stand in empty space. A child that needs more than its equal part gets it from
/// the others; only when all of them together do not fit does everyone give a little.
struct SharedRow: Layout {
    var spacing: CGFloat = 2

    /// How wide each child gets.
    static func widths(for wanted: [CGFloat], in room: CGFloat) -> [CGFloat] {
        guard !wanted.isEmpty else { return [] }
        let total = wanted.reduce(0, +)
        if total >= room { return wanted.map { total > 0 ? $0 / total * room : 0 } }
        // Whoever needs more than an equal part of what is left keeps what it needs.
        var fixed = Set<Int>()
        while true {
            let left = room - fixed.reduce(0) { $0 + wanted[$1] }
            let part = left / CGFloat(max(1, wanted.count - fixed.count))
            let more = wanted.indices.filter { !fixed.contains($0) && wanted[$0] > part }
            if more.isEmpty { return wanted.indices.map { fixed.contains($0) ? wanted[$0] : part } }
            fixed.formUnion(more)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let own = ideal.reduce(0) { $0 + $1.width } + gaps(subviews.count)
        return CGSize(
            width: proposal.width.map { $0.isFinite ? $0 : own } ?? own,
            height: ideal.map(\.height).max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let widths = Self.widths(
            for: subviews.map { $0.sizeThatFits(.unspecified).width },
            in: max(0, bounds.width - gaps(subviews.count))
        )
        var left = bounds.minX
        for (subview, width) in zip(subviews, widths) {
            subview.place(
                at: CGPoint(x: left, y: bounds.minY),
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
            left += width + spacing
        }
    }

    private func gaps(_ count: Int) -> CGFloat {
        spacing * CGFloat(max(0, count - 1))
    }
}
