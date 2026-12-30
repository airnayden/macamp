// CoverColours — lights a part of the window in two colours taken from the cover of the
// song that is playing.
import DesignSystem
import SwiftUI

extension View {
    /// The lamps, meters and lit keys inside follow the cover, song by song.
    func followsCoverColours() -> some View {
        modifier(CoverColours())
    }
}

private struct CoverColours: ViewModifier {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    /// The colours found last. A screen opens in them: fading into colours the player bar
    /// already shows would draw everything on it anew, frame by frame, just as it comes in.
    private static var latest: AlbumTheme?

    @State private var theme = CoverColours.latest

    func body(content: Content) -> some View {
        content
            .coverGlow(glow)
            .themePresentation(presentation)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: settings.designTokens.motion.expressive),
                value: theme?.glow
            )
            .task(id: AlbumThemeKey(contentHash: environment.player.artwork?.contentHash, options: presentation)) {
                let found = await AlbumArtTheming.theme(
                    forArtwork: environment.player.artwork?.data,
                    options: presentation
                )
                guard !Task.isCancelled else { return }
                Self.latest = found
                if theme != found { theme = found }
            }
    }

    private var glow: CoverGlow {
        if settings.themePreset == .tube { return .wire }
        return settings.usesCoverColours ? theme?.glow ?? .macAMP : .macAMP
    }

    private var presentation: ThemePresentationOptions {
        ThemePresentationOptions(
            reduceTransparency: reduceTransparency,
            reduceMotion: reduceMotion,
            increaseContrast: contrast == .increased
        )
    }
}
