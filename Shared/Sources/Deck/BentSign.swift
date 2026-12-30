import SwiftUI

/// Play or pause as one thin tube bent around its outline.
struct BentSign: Shape {
    let isPause: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard isPause else {
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX + rect.width * 0.06, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.maxY))
            path.closeSubpath()
            return path
        }
        let bar = CGSize(width: rect.width * 0.32, height: rect.height)
        for left in [rect.minX + rect.width * 0.03, rect.maxX - rect.width * 0.03 - bar.width] {
            path.addRoundedRect(
                in: CGRect(origin: CGPoint(x: left, y: rect.minY), size: bar),
                cornerSize: CGSize(width: 1.5, height: 1.5)
            )
        }
        return path
    }
}
