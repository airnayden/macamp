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

    @State private var theme: AlbumTheme?

    func body(content: Content) -> some View {
        content
            .coverGlow(theme?.glow ?? .macAMP)
            .themePresentation(presentation)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: settings.designTokens.motion.expressive),
                value: theme?.glow
            )
            .task(id: AlbumThemeKey(contentHash: environment.player.artwork?.contentHash, options: presentation)) {
                theme = await AlbumArtTheming.theme(
                    forArtwork: environment.player.artwork?.data,
                    options: presentation
                )
            }
    }

    private var presentation: ThemePresentationOptions {
        ThemePresentationOptions(
            reduceTransparency: reduceTransparency,
            reduceMotion: reduceMotion,
            increaseContrast: contrast == .increased
        )
    }
}
