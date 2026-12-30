// CassetteFace — one side of the cassette in the deck: shell, paper label and lettering.
//
// Drawn in units of a 640 by 400 cassette. The reels and hubs are not part of it; they
// turn, so `CassetteView` puts them on top as layers of their own.
import AppKit
import DesignSystem
import ViewModels

struct CassetteFace: Equatable {
    static let size = CGSize(width: 640, height: 400)
    /// The window the reels are seen through, and where their centres are.
    static let window = CGRect(x: 128, y: 126, width: 384, height: 128)
    static let hubs = [CGPoint(x: 212, y: 190), CGPoint(x: 428, y: 190)]
    static let hubRadius: CGFloat = 33

    var title: String
    var detail: String
    var label: TapeLabel
    /// Only then does it say which one is up.
    var hasTwoSides = false

    private static let paper = ColorValue(hex: 0xF6EBDA)
    private static let crease = ColorValue(hex: 0xC9B79C)
    private static let rim = ColorValue(hex: 0x6B6370)
    private static let hole = ColorValue(hex: 0x0D0713)

    /// How wide a reel is with this share of the tape on it.
    static func reelRadius(_ share: Double) -> CGFloat {
        (1600 + min(1, max(0, share)) * 9200).squareRoot()
    }

    @MainActor
    func draw(_ side: Tape.Side, in context: CGContext) {
        drawShell(context)
        drawPaper(context)
        drawWords(side, context)
        context.fill(Self.window, radius: 64, Self.hole)
        context.setStrokeColor(Self.crease.cgColor)
        context.setLineWidth(3)
        context.addPath(CGPath(roundedRect: Self.window, cornerWidth: 64, cornerHeight: 64, transform: nil))
        context.strokePath()
        drawFoot(context)
    }

    private func drawShell(_ context: CGContext) {
        let shape = CGPath(
            roundedRect: CGRect(x: 1, y: 1, width: 638, height: 398),
            cornerWidth: 20,
            cornerHeight: 20,
            transform: nil
        )
        context.saveGState()
        context.addPath(shape)
        context.clip()
        if let plastic = LayerDrawing.gradient([(ColorValue(hex: 0x38333D), 0), (ColorValue(hex: 0x17141A), 1)]) {
            context.drawLinearGradient(plastic, start: .zero, end: CGPoint(x: 0, y: 400), options: [])
        }
        context.restoreGState()
        context.setStrokeColor(Self.rim.cgColor)
        context.setLineWidth(2)
        context.addPath(shape)
        context.strokePath()
        for screw in [CGPoint(x: 20, y: 20), CGPoint(x: 620, y: 20), CGPoint(x: 20, y: 380), CGPoint(x: 620, y: 380)] {
            context.circle(screw, radius: 7, ColorValue(hex: 0x4A434F))
            context.line(
                from: CGPoint(x: screw.x - 4, y: screw.y),
                to: CGPoint(x: screw.x + 4, y: screw.y),
                width: 2,
                ColorValue(hex: 0x17101D)
            )
        }
    }

    private func drawPaper(_ context: CGContext) {
        let paper = CGRect(x: 40, y: 30, width: 560, height: 272)
        context.saveGState()
        context.addPath(CGPath(roundedRect: paper, cornerWidth: 12, cornerHeight: 12, transform: nil))
        context.clip()
        context.fill(paper, Self.paper)
        context.fill(CGRect(x: 40, y: 214, width: 560, height: 24.5), label.stripe)
        context.fill(CGRect(x: 40, y: 238, width: 560, height: 24.5), label.band)
        context.fill(CGRect(x: 40, y: 262, width: 560, height: 40), label.shell)
        context.restoreGState()
        context.line(from: CGPoint(x: wordsLeft, y: 108), to: CGPoint(x: 582, y: 108), width: 2, Self.crease)
    }

    /// Where the lettering begins: beside the letter of the side, or in its place.
    private var wordsLeft: CGFloat {
        hasTwoSides ? 118 : 62
    }

    @MainActor
    private func drawWords(_ side: Tape.Side, _ context: CGContext) {
        if hasTwoSides {
            context.fill(CGRect(x: 60, y: 48, width: 40, height: 40), radius: 5, label.shell)
            let letter = Self.words(side == .front ? "A" : "B", size: 28, bold: true, Self.paper)
            let letterWidth = letter.size().width
            Self.draw(letter, baseline: CGPoint(x: 80 - letterWidth / 2, y: 78), width: 40)
        }

        let room = 582 - wordsLeft
        let full = Self.words(title, size: 29, bold: true, ColorValue(hex: 0x2A1240))
        let size = max(19, min(29, 29 * room / max(1, full.size().width)))
        Self.draw(
            Self.words(title, size: size, bold: true, ColorValue(hex: 0x2A1240)),
            baseline: CGPoint(x: wordsLeft, y: 70),
            width: room
        )
        Self.draw(
            Self.words(detail, size: 19, bold: false, ColorValue(hex: 0x5A4468)),
            baseline: CGPoint(x: wordsLeft, y: 97),
            width: room
        )
    }

    /// The thicker edge where the head goes in, with its holes.
    private func drawFoot(_ context: CGContext) {
        context.setFillColor(ColorValue(hex: 0x232026).cgColor)
        context.setStrokeColor(Self.rim.cgColor)
        context.setLineWidth(2)
        context.addLines(between: [
            CGPoint(x: 140, y: 399), CGPoint(x: 162, y: 333), CGPoint(x: 478, y: 333), CGPoint(x: 500, y: 399),
        ])
        context.closePath()
        context.drawPath(using: .fillStroke)
        for hole in [CGPoint(x: 214, y: 372), CGPoint(x: 426, y: 372)] {
            context.circle(hole, radius: 10, Self.hole)
        }
        for left in [284.0, 338.0] {
            context.fill(CGRect(x: left, y: 362, width: 18, height: 18), radius: 3, Self.hole)
        }
    }

    /// The white wheel in the middle of a reel, in a square of twice its radius.
    static func drawHub(in context: CGContext) {
        let cream = ColorValue(hex: 0xF4ECE0)
        let centre = CGPoint(x: hubRadius, y: hubRadius)
        context.circle(centre, radius: hubRadius, cream)
        context.circle(centre, radius: 22, ColorValue(hex: 0x17101D))
        for tooth in 0 ..< 6 {
            context.saveGState()
            context.translateBy(x: centre.x, y: centre.y)
            context.rotate(by: CGFloat(tooth) * .pi / 3)
            context.fill(CGRect(x: -3, y: -24, width: 6, height: 12), cream)
            context.restoreGState()
        }
    }

    private static func words(_ text: String, size: CGFloat, bold: Bool, _ color: ColorValue) -> NSAttributedString {
        let name = bold ? HiFiFont.boldName : HiFiFont.regularName
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        return NSAttributedString(string: text, attributes: [
            .font: NSFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular),
            .foregroundColor: NSColor(cgColor: color.cgColor) ?? .black,
            .paragraphStyle: paragraph,
        ])
    }

    /// Draws one line, cut short with dots where it does not fit.
    @MainActor
    private static func draw(_ words: NSAttributedString, baseline: CGPoint, width: CGFloat) {
        guard words.length > 0, let font = words.attribute(.font, at: 0, effectiveRange: nil) as? NSFont else { return }
        let height = ceil(font.ascender - font.descender)
        words.draw(with: CGRect(
            x: baseline.x,
            y: baseline.y - font.ascender,
            width: width,
            height: height
        ), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}
