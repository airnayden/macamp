// MacAMPBackdrop — the MacAMP artwork behind the interface.
//
// `.stage` is the main window's: the picture at nearly full strength, night in dark
// appearance and the same street by day in light, with a light wash where the controls
// stand. Lists put their own soft shade behind each title (`wordShade`), so the picture
// stays bright everywhere nobody is reading.
//
// `.faint` is the quiet wash behind the full-window overlays, which carry text straight
// on it. Keep its two opacities in step with the contrast floors in `ContrastTests`.
import DesignSystem
import SwiftUI

struct MacAMPBackdrop: View {
    enum Strength { case stage, faint }

    var strength: Strength = .faint

    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if settings.themePreset == .macAMP {
            picture
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var picture: some View {
        switch strength {
        case .stage:
            StagePicture()
        case .faint:
            Image("Splash")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .opacity(scheme == .dark ? 0.12 : 0.06)
                .clipped()
        }
    }
}

/// Where the picture sits in a window of a given size.
enum StageGeometry {
    /// Height over width of both pictures.
    static let aspect: CGFloat = 1024 / 1536

    /// Fills the window and is centred sideways. What does not fit in height is taken
    /// mostly from the bottom, so the bolt keeps its tip and the name stays in view.
    static func frame(in size: CGSize) -> CGRect {
        let width = max(size.width, size.height / aspect)
        let height = width * aspect
        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) * 0.24,
            width: width,
            height: height
        )
    }
}

private struct StagePicture: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ground = tokens.hifi.stage.resolve(scheme)
        GeometryReader { proxy in
            let frame = StageGeometry.frame(in: proxy.size)
            Image(scheme == .dark ? "Splash" : "SplashDay")
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .opacity(0.86)
        }
        .overlay { wash(ground) }
        .background(ground)
        .clipped()
    }

    private func wash(_ ground: Color) -> some View {
        ZStack {
            LinearGradient(
                colors: [ground.opacity(0.34), ground.opacity(0)],
                startPoint: .leading,
                endPoint: .center
            )
            LinearGradient(
                stops: [
                    Gradient.Stop(color: ground.opacity(0.24), location: 0),
                    Gradient.Stop(color: ground.opacity(0.34), location: 0.14),
                    Gradient.Stop(color: ground.opacity(0.4), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            if scheme == .dark {
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: ground.opacity(0), location: 0.74),
                        Gradient.Stop(color: ground.opacity(0.6), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }
}
