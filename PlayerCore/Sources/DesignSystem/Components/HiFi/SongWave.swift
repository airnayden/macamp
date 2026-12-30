// SongWave — the song's loudness drawn as the lit cells of a hi-fi display.
//
// The wave is the seek control of the hi-fi look: everything already played is lit in
// the cover's colours, the rest is dark, and a bright line marks the position. Below it
// runs a ruler with minute marks and a gold bar over the part replayed most.
//
// On the tube look's lit dial it is printed in dark ink instead, and the position is the
// red needle of a radio's tuning scale.
//
// The geometry lives in `SongWaveGeometry`, a plain enum, NOT on the view: every member
// of a `View` inherits main-actor isolation, and the maths has to be callable from a
// nonisolated test (the `ReplayHeatGeometry` precedent).
import SwiftUI

public enum SongWaveGeometry {
    /// Cell grid, in points. Each cell is a point smaller than its pitch on both axes.
    public static let columnPitch: CGFloat = 4
    public static let rowPitch: CGFloat = 2.75
    public static let waveHeight: CGFloat = 44
    public static let rulerHeight: CGFloat = 25

    public static func columnCount(width: CGFloat) -> Int {
        max(0, Int((width / columnPitch).rounded(.down)))
    }

    public static var rowCount: Int {
        Int((waveHeight / rowPitch).rounded(.down))
    }

    /// Lit rows per column, resampled from any number of `0...1` levels.
    ///
    /// Each column shows the loudest level it covers, so a short hit stays visible in a
    /// narrow window. Every column has at least one lit row — silence is a flat line, not
    /// a gap — and so does a song that has not been measured yet (`levels` empty).
    public static func rows(for levels: [Float], columns: Int, rise: Double = 1) -> [Int] {
        guard columns > 0 else { return [] }
        guard !levels.isEmpty else { return [Int](repeating: 1, count: columns) }
        let span = Double(levels.count) / Double(columns)
        return (0 ..< columns).map { column in
            let lower = min(levels.count - 1, Int(Double(column) * span))
            let upper = min(levels.count, max(lower + 1, Int((Double(column + 1) * span).rounded(.up))))
            let loudest = levels[lower ..< upper].reduce(Float(0)) { max($0, $1.isFinite ? $1 : 0) }
            let height = Double(min(1, loudest)) * rise.clampedUnit * Double(rowCount)
            return max(1, Int(height.rounded()))
        }
    }

    /// A position as `2:13`, or `1:02:13` past the hour. Shared by the ruler and the
    /// clock beside it, so the two can never spell the same moment differently.
    public static func clock(_ seconds: Double) -> String {
        let total = seconds.isFinite ? max(0, Int(seconds.rounded())) : 0
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Seconds between two numbered marks, picked so the numbers never crowd.
    public static func markStep(duration: Double, width: CGFloat, spacing: CGFloat = 62) -> Double {
        let steps: [Double] = [15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 14400]
        guard duration > 0, width > 0 else { return 60 }
        let fitting = max(1, Double(width / spacing))
        return steps.first { duration / $0 <= fitting } ?? duration
    }

    /// The stretch around the most replayed moment, as fractions of the song.
    ///
    /// Grows outwards from the peak while the neighbours stay close to it, and never
    /// claims more than a quarter of the song — a flat history has no "best part".
    public static func hotspot(in intensities: [Float]) -> ClosedRange<Double>? {
        guard ReplayHeatGeometry.hasContent(intensities) else { return nil }
        let values = intensities.map { $0.isFinite ? $0 : 0 }
        guard let peak = values.indices.max(by: { values[$0] < values[$1] }) else { return nil }
        let floor = values[peak] * 0.6
        let limit = max(1, values.count / 4)
        var lower = peak
        var upper = peak
        while upper - lower + 1 < limit {
            let left = lower > 0 ? values[lower - 1] : -1
            let right = upper < values.count - 1 ? values[upper + 1] : -1
            guard max(left, right) >= floor else { break }
            if left >= right { lower -= 1 } else { upper += 1 }
        }
        if upper - lower + 1 >= limit, values.allSatisfy({ $0 >= floor }) { return nil }
        return Double(lower) / Double(values.count) ... Double(upper + 1) / Double(values.count)
    }
}

/// Draws the wave, the ruler and the position line. Takes no input: the host puts a
/// gesture and an accessibility element around it.
public struct SongWave: View, Animatable {
    private let levels: [Float]
    private let progress: Double
    private let duration: Double
    private let hotspot: ClosedRange<Double>?
    private var rise: Double
    private let endLabel: String?

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow

    /// - Parameters:
    ///   - levels: loudness over the song, `0...1`; empty draws a flat line.
    ///   - progress: played share, `0...1`. The position line is hidden without a duration.
    ///   - rise: `0` flat, `1` full height — animate it to let the wave grow in.
    ///   - endLabel: printed at the right end of the ruler, in place of a mark there.
    public init(
        levels: [Float],
        progress: Double,
        duration: Double,
        hotspot: ClosedRange<Double>? = nil,
        rise: Double = 1,
        endLabel: String? = nil
    ) {
        self.levels = levels
        self.progress = progress.clampedUnit
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.hotspot = hotspot
        self.rise = rise
        self.endLabel = endLabel
    }

    public nonisolated var animatableData: Double {
        get { rise }
        set { rise = newValue }
    }

    public var body: some View {
        Canvas { context, size in
            drawWave(in: context, width: size.width)
            drawRuler(in: context, width: size.width)
        }
        .overlay(alignment: .topLeading) { playhead }
        .frame(height: SongWaveGeometry.waveHeight + 4 + SongWaveGeometry.rulerHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var onDial: Bool {
        tokens.look == .tube
    }

    private func drawWave(in context: GraphicsContext, width: CGFloat) {
        let columns = SongWaveGeometry.columnCount(width: width)
        guard columns > 0 else { return }
        let rows = SongWaveGeometry.rows(for: levels, columns: columns, rise: rise)
        let pitch = width / CGFloat(columns)
        let played = duration > 0 ? progress * width : 0
        var lit = Path()
        var dark = Path()
        for (column, count) in rows.enumerated() {
            let left = CGFloat(column) * pitch
            if onDial {
                let height = CGFloat(count) * SongWaveGeometry.rowPitch
                let bar = CGRect(x: left, y: SongWaveGeometry.waveHeight - height, width: pitch / 2, height: height)
                if left + pitch / 2 <= played { lit.addRect(bar) } else { dark.addRect(bar) }
                continue
            }
            for row in 0 ..< count {
                let cell = CGRect(
                    x: left,
                    y: SongWaveGeometry.waveHeight - CGFloat(row + 1) * SongWaveGeometry.rowPitch + 1,
                    width: pitch - 1,
                    height: SongWaveGeometry.rowPitch - 1
                )
                if left + pitch / 2 <= played { lit.addRect(cell) } else { dark.addRect(cell) }
            }
        }
        if onDial {
            context.fill(dark, with: .color(DialInk.faint))
            context.fill(lit, with: .color(DialInk.strong))
            return
        }
        context.fill(dark, with: .color(tokens.hifi.cellOff.color))
        context.fill(lit, with: .linearGradient(
            Gradient(colors: [glow.high.color, glow.low.color]),
            startPoint: CGPoint(x: 0, y: SongWaveGeometry.waveHeight * 0.1),
            endPoint: CGPoint(x: 0, y: SongWaveGeometry.waveHeight)
        ))
    }

    private func drawRuler(in context: GraphicsContext, width: CGFloat) {
        let top = SongWaveGeometry.waveHeight + 4
        guard duration > 0 else { return }
        let step = SongWaveGeometry.markStep(duration: duration, width: width)
        let minor = step / 4
        var lines = Path()
        for index in 0 ... Int(duration / minor) {
            let position = CGFloat(Double(index) * minor / duration) * width
            guard position <= width - 1 else { break }
            lines.addRect(CGRect(x: position, y: top, width: 1, height: index.isMultiple(of: 4) ? 9 : 5))
        }
        context.fill(lines, with: .color(onDial ? DialInk.strong : tokens.hifi.ruler.color))

        let gold = onDial ? DialInk.strong : tokens.hifi.gold.dark.color
        let end = endLabel == nil ? width - 16 : width - 74
        for index in 0 ... Int(duration / step) {
            let seconds = Double(index) * step
            let position = CGFloat(seconds / duration) * width
            guard position <= end else { break }
            context.draw(
                Text(verbatim: SongWaveGeometry.clock(seconds)).font(tokens.display(12)).foregroundStyle(gold),
                at: CGPoint(x: position, y: top + 11),
                anchor: index == 0 ? .topLeading : .top
            )
        }
        if let endLabel {
            context.draw(
                Text(verbatim: endLabel).font(tokens.display(12)).foregroundStyle(gold),
                at: CGPoint(x: width, y: top + 11),
                anchor: .topTrailing
            )
        }
        if let hotspot {
            let bar = CGRect(
                x: hotspot.lowerBound * width,
                y: top,
                width: (hotspot.upperBound - hotspot.lowerBound) * width,
                height: 3
            )
            context.fill(Path(bar), with: .color(onDial ? DialInk.red : gold))
        }
    }

    @ViewBuilder
    private var playhead: some View {
        if duration > 0 {
            GeometryReader { proxy in
                if onDial {
                    DialInk.red
                        .shadow(color: .black.opacity(0.35), radius: 1.5, x: 1.5)
                        .frame(width: 2.5, height: 91)
                        .offset(x: progress * proxy.size.width - 1.25, y: -9)
                } else {
                    Rectangle()
                        .fill(tokens.hifi.playhead.color)
                        .shadow(color: glow.low.color.opacity(0.8), radius: 5)
                        .shadow(color: glow.low.color.opacity(0.6), radius: 2)
                        .frame(width: 2, height: SongWaveGeometry.waveHeight + 15)
                        .offset(x: progress * proxy.size.width - 1, y: -4)
                }
            }
        }
    }
}
