// ListeningBars — counts as columns of lit segments behind glass, the busiest one brightest.
// The pointer reads any other column out.
import DesignSystem
import SwiftUI

struct ListeningBar: Equatable {
    /// "22:00", "Friday".
    let name: String
    /// What stands under the column; most hours have nothing.
    var mark: String?
    let plays: Int

    /// The place of the highest count, the first one of equals; `nil` when all are zero.
    static func busiest(_ counts: [Int]) -> Int? {
        guard let most = counts.max(), most > 0 else { return nil }
        return counts.firstIndex(of: most)
    }
}

struct ListeningBars: View {
    let bars: [ListeningBar]
    /// What VoiceOver says instead of reading the columns one by one.
    let summary: LocalizedStringResource
    let identifier: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @State private var pointed: Int?

    private static let edge: CGFloat = 14
    private static let readingHeight: CGFloat = 32
    private static let marksHeight: CGFloat = 28
    private static let segment: CGFloat = 4
    private static let gap: CGFloat = 2

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in draw(&context, size) }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case let .active(point): pointed = column(at: point.x, width: proxy.size.width)
                    case .ended: pointed = nil
                    }
                }
        }
        .onGlass(cornerRadius: 8)
        .accessibilityElement()
        .accessibilityLabel(Text(summary))
        .accessibilityIdentifier(identifier)
    }

    private func column(at place: CGFloat, width: CGFloat) -> Int? {
        let slot = (width - Self.edge * 2) / CGFloat(max(1, bars.count))
        let index = Int(((place - Self.edge) / slot).rounded(.down))
        return bars.indices.contains(index) ? index : nil
    }

    // MARK: Drawing

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        let slot = (size.width - Self.edge * 2) / CGFloat(max(1, bars.count))
        let bottom = size.height - Self.marksHeight
        let most = bars.map(\.plays).max() ?? 0
        let rows = max(1, Int((bottom - Self.readingHeight + Self.gap) / (Self.segment + Self.gap)))
        let bright = pointed ?? ListeningBar.busiest(bars.map(\.plays))
        for (index, bar) in bars.enumerated() {
            let left = Self.edge + slot * CGFloat(index) + slot * 0.13
            let share = most > 0 ? Double(bar.plays) / Double(most) : 0
            let lit = bar.plays > 0 ? max(1, Int((Double(rows) * share).rounded())) : 0
            for row in 0 ..< max(1, lit) {
                let box = CGRect(
                    x: left,
                    y: bottom - CGFloat(row + 1) * (Self.segment + Self.gap) + Self.gap,
                    width: slot * 0.74,
                    height: Self.segment
                )
                let level = Double(row) / Double(rows)
                let color = lit == 0 ? tokens.hifi.cellOff : ink(level, isBright: index == bright)
                context.fill(Path(roundedRect: box, cornerRadius: 0.8), with: .color(color.color))
            }
            if let mark = bar.mark {
                let words = context.resolve(
                    Text(verbatim: mark).font(HiFiFont.display(12)).foregroundStyle(tokens.hifi.gold.dark.color)
                )
                context.draw(words, at: CGPoint(x: left + slot * 0.37, y: bottom + 15))
            }
        }
        if let bright, bars.indices.contains(bright) {
            read(bars[bright], over: Self.edge + slot * (CGFloat(bright) + 0.5), in: size, &context)
        }
    }

    /// The colours of the playing cover, warmer the higher they stand.
    private func ink(_ level: Double, isBright: Bool) -> ColorValue {
        isBright
            ? tokens.hifi.gold.dark.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.1 + level * 0.5)
            : glow.low.mixed(with: glow.high, amount: level)
    }

    private func read(_ bar: ListeningBar, over centre: CGFloat, in size: CGSize, _ context: inout GraphicsContext) {
        let plays = context.resolve(
            Text(StatsPanelStrings.playCount(bar.plays))
                .font(HiFiFont.display(13.5, bold: true))
                .foregroundStyle(tokens.hifi.gold.dark.mixed(with: ColorValue(hex: 0xFFFFFF), amount: 0.5).color)
        )
        let name = context.resolve(
            Text(verbatim: bar.name).font(HiFiFont.display(13.5)).foregroundStyle(tokens.hifi.textSoft.dark.color)
        )
        let nameWidth = name.measure(in: size).width
        let width = nameWidth + 8 + plays.measure(in: size).width
        let left = min(max(centre - width / 2, Self.edge), max(Self.edge, size.width - Self.edge - width))
        context.draw(name, at: CGPoint(x: left, y: 17), anchor: .leading)
        context.draw(plays, at: CGPoint(x: left + nameWidth + 8, y: 17), anchor: .leading)
    }
}
