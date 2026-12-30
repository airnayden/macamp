// MacAMPBackdrop — the MacAMP artwork behind every screen: night in dark appearance, the same
// street by day in light, and the amber one of the tube look.
//
// It is as strong as asked for in Settings. The motto under the name is painted over, because a
// list always stands on it and two texts on top of each other cannot be read.
import DesignSystem
import SwiftUI

struct MacAMPBackdrop: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ground = tokens.hifi.stage.resolve(scheme)
        GeometryReader { proxy in
            let frame = StageGeometry.phoneFrame(in: proxy.size)
            Image(settings.artworkName(for: scheme))
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .mask { MottoGap() }
                .mask(LinearGradient(
                    stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .offset(x: frame.minX, y: frame.minY)
                .opacity(opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: opacity)
        }
        .overlay {
            LinearGradient(
                colors: [ground.opacity(0.2), ground.opacity(0.4)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .background(ground)
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var opacity: Double {
        // In amber the picture has no colours to stand out by, so it is let through a bit more.
        settings.themePreset == .tube ? min(1, settings.artworkStrength * 1.5) : settings.artworkStrength
    }
}

/// Everything of the picture but its motto, with a soft edge.
private struct MottoGap: View {
    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / NightPicture.size.width
            let motto = NightPicture.motto
            Color.black
                .overlay {
                    Rectangle()
                        .frame(width: motto.width * scale, height: motto.height * scale)
                        .blur(radius: 14 * scale)
                        .position(x: motto.midX * scale, y: motto.midY * scale)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
        }
    }
}

extension AppSettings {
    /// The MacAMP artwork as the chosen look has it.
    func artworkName(for scheme: ColorScheme) -> String {
        if themePreset == .tube { return "SplashTube" }
        return scheme == .dark ? "Splash" : "SplashDay"
    }
}

extension View {
    /// Lets a screen stand on the artwork.
    func onStage() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { MacAMPBackdrop() }
            .toolbarBackground(.hidden, for: .navigationBar)
    }

    /// The same for a sheet, whose lists and forms are the system's.
    func sheetOnStage() -> some View {
        modifier(SheetOnStage())
    }

    /// Lays the rows of a system form on the dark glass of the cards.
    func hiFiRows() -> some View {
        modifier(HiFiRows())
    }
}

private struct SheetOnStage: ViewModifier {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .onStage()
            .tint(tokens.hifi.gold.resolve(scheme))
    }
}

private struct HiFiRows: ViewModifier {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .listRowBackground(tokens.hifi.panel.resolve(scheme).opacity(reduceTransparency ? 1 : 0.8))
            .listRowSeparatorTint(tokens.hifi.veil.resolve(scheme).opacity(0.14))
    }
}
