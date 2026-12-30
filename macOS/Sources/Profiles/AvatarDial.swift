// AvatarDial — somebody's picture set into a dial, with a ring of marks that is lit for
// whoever is listening.
import DesignSystem
import Persistence
import SwiftUI

struct AvatarDial<Face: View>: View {
    let size: CGFloat
    var isLit = false
    var isHovered = false
    @ViewBuilder var face: Face

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    private static var markCount: Int {
        48
    }

    var body: some View {
        ZStack {
            marks
            Circle()
                .fill(tokens.hifi.glass.color)
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.5), .white.opacity(0.08), .white.opacity(0.24)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                }
                .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: 6, y: 4)
                .padding(size * 0.105)
            face
                .frame(width: size * 0.7, height: size * 0.7)
                .clipShape(Circle())
        }
        .frame(width: size, height: size)
    }

    private var marks: some View {
        let color = isLit
            ? glow.high.color
            : tokens.hifi.veil.resolve(scheme).opacity(isHovered ? 0.6 : 0.3)
        return Canvas { context, area in
            let centre = CGPoint(x: area.width / 2, y: area.height / 2)
            let outer = area.width / 2
            var path = Path()
            for index in 0 ..< Self.markCount {
                let angle = Double(index) / Double(Self.markCount) * 2 * .pi
                let direction = CGPoint(x: cos(angle), y: sin(angle))
                path.move(to: CGPoint(
                    x: centre.x + direction.x * outer * 0.89, y: centre.y + direction.y * outer * 0.89
                ))
                path.addLine(to: CGPoint(
                    x: centre.x + direction.x * outer * 0.985, y: centre.y + direction.y * outer * 0.985
                ))
            }
            context.stroke(path, with: .color(color), lineWidth: 1.8)
        }
        .shadow(color: isLit && scheme == .dark ? glow.high.color.opacity(0.7) : .clear, radius: 3)
    }
}

extension AvatarDial where Face == ProfileAvatarView {
    init(profile: ProfileRecord, size: CGFloat, isLit: Bool = false, isHovered: Bool = false) {
        self.init(size: size, isLit: isLit, isHovered: isHovered) {
            ProfileAvatarView(
                preset: ProfileAvatarPreset(id: profile.avatarId),
                imagePath: profile.avatarImagePath,
                size: size * 0.7
            )
        }
    }
}
