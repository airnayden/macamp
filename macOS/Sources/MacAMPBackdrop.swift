// MacAMPBackdrop — the MacAMP artwork behind the interface: night in dark appearance, the
// same street by day in light. The tube look has it in the light of a heated wire.
//
// `.stage` is the main window's: as strong as asked for in Settings, with a light wash where
// the controls stand. Lists put their own soft shade behind each title (`wordShade`), so
// the picture stays brighter everywhere nobody is reading.
//
// `.open` is the picture itself, for screens whose words all stand on metal.
import DesignSystem
import SwiftUI

struct MacAMPBackdrop: View {
    enum Strength { case stage, open }

    var strength: Strength = .stage

    var body: some View {
        StagePicture(strength: strength)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension AppSettings {
    /// The MacAMP artwork as the chosen look has it.
    func artworkName(for scheme: ColorScheme) -> String {
        if themePreset == .tube { return "SplashTube" }
        return scheme == .dark ? "Splash" : "SplashDay"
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
    let strength: MacAMPBackdrop.Strength

    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ground = tokens.hifi.stage.resolve(scheme)
        GeometryReader { proxy in
            let frame = StageGeometry.frame(in: proxy.size)
            Image(settings.artworkName(for: scheme))
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .opacity(opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: opacity)
        }
        .overlay { if strength == .stage { wash(ground) } }
        .background(ground)
        .clipped()
    }

    private var opacity: Double {
        guard strength == .stage else { return 1 }
        let asked = settings.artworkStrength(whileBrowsing: nav.isBrowsing)
        // In amber the picture has no colours to stand out by, so it is let through a bit more.
        return settings.themePreset == .tube ? min(1, asked * 1.5) : asked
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
