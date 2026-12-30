import DesignSystem
import SwiftUI

/// The picture has a motto of its own where the words of the song stand. It gives way to them.
struct MottoShade: View {
    let scene: NightScene
    /// Where the picture lies in a view of a given size.
    var place: (CGSize) -> CGRect = StageGeometry.frame

    @Environment(\.designTokens) private var tokens

    /// Fades out to the sides and downwards. At the top it ends quickly: the name stands there.
    private static let sides: [Gradient.Stop] = [
        .init(color: .clear, location: 0), .init(color: .black, location: 0.17),
        .init(color: .black, location: 0.83), .init(color: .clear, location: 1),
    ]
    private static let height: [Gradient.Stop] = [
        .init(color: .clear, location: 0), .init(color: .black, location: 0.1),
        .init(color: .black, location: 0.6), .init(color: .clear, location: 1),
    ]

    var body: some View {
        GeometryReader { proxy in
            let picture = place(proxy.size)
            let scale = picture.width / NightPicture.size.width
            let motto = NightPicture.motto
            LinearGradient(colors: scene.water(tokens.look).map(\.color), startPoint: .top, endPoint: .bottom)
                .mask(LinearGradient(stops: Self.sides, startPoint: .leading, endPoint: .trailing))
                .mask(LinearGradient(stops: Self.height, startPoint: .top, endPoint: .bottom))
                .frame(width: motto.width * scale, height: motto.height * scale)
                .position(x: picture.minX + motto.midX * scale, y: picture.minY + motto.midY * scale)
        }
    }
}
