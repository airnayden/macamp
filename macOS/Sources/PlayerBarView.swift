// PlayerBarView — the hi-fi pinned to the bottom of the window.
//
// One slab of brushed metal, black in dark appearance and silver in light, carrying
// from left to right: the song (cover, title, artist, format, heart), the three
// transport keys, a black glass display with the song's own loudness wave, the extra
// keys (shuffle, repeat, karaoke, sound) and a volume knob. Two colours taken from the
// cover light the play key, the wave, the clock and the ring of the knob.
//
// Every zone is its own view and reads only its own slice of the `PlayerViewModel`:
// the 0.5 s progress ticker lives in the display and never re-renders the rest of the
// bar. The colours and tokens are applied once here so every zone inherits them.
//
// What the bar does at each window width is decided in `PlayerBarLayout`.
import DesignSystem
import GRDB
import Persistence
import SwiftUI

struct PlayerBarView: View {
    @Binding var showRightPanel: Bool
    var onIdentityTap: (() -> Void)?
    var onProfileTap: (() -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var albumTheme: AlbumTheme?
    @State private var trackRecord: TrackRecord?

    var body: some View {
        GeometryReader { proxy in
            zones(PlayerBarLayout(width: proxy.size.width, showsProfile: settings.profilesEnabled))
        }
        .frame(height: PlayerBarLayout.height)
        .frame(maxWidth: .infinity)
        .background { MetalSurface() }
        .background(alignment: .top) { castShadow }
        .designTokens(settings.designTokens)
        .coverGlow(albumTheme?.glow ?? .macAMP)
        .themePresentation(presentation)
        .animation(themeAnimation, value: albumTheme)
        .task(id: themeKey) { albumTheme = await loadTheme() }
        .task(id: environment.player.currentTrack?.trackID) { loadTrackRecord() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.bar")
    }

    private func zones(_ layout: PlayerBarLayout) -> some View {
        HStack(spacing: layout.gap) {
            if layout.showsProfile {
                ProfileAvatarButton(action: { onProfileTap?() })
            }
            PlayerBarIdentity(layout: layout, trackRecord: trackRecord, onIdentityTap: onIdentityTap)
            PlayerBarTransport(layout: layout)
            PlayerBarDisplay(layout: layout)
            PlayerBarExtras(layout: layout)
            PlayerBarVolume(diameter: layout.knobSize)
        }
        .padding(.horizontal, layout.edgePadding)
        .padding(.top, PlayerBarLayout.topPadding)
        .padding(.bottom, PlayerBarLayout.bottomPadding)
    }

    /// The bar stands in front of the lists. A plain gradient rather than a `shadow`,
    /// which would have to be recomputed for the whole window width on every redraw.
    private var castShadow: some View {
        LinearGradient(
            colors: [.black.opacity(0), .black.opacity(scheme == .dark ? 0.5 : 0.1)],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 22)
        .offset(y: -22)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var presentation: ThemePresentationOptions {
        ThemePresentationOptions(
            reduceTransparency: reduceTransparency,
            reduceMotion: reduceMotion,
            increaseContrast: contrast == .increased
        )
    }
}

// MARK: - Cover colours + track record

private extension PlayerBarView {
    var themeAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: settings.designTokens.motion.expressive)
    }

    var themeKey: AlbumThemeKey {
        AlbumThemeKey(contentHash: environment.player.artwork?.contentHash, options: presentation)
    }

    func loadTrackRecord() {
        guard let trackID = environment.player.currentTrack?.trackID else {
            trackRecord = nil
            return
        }
        trackRecord = try? environment.database.writer.read { db in
            try TrackRecord.fetchOne(db, key: trackID)
        }
    }

    func loadTheme() async -> AlbumTheme? {
        await AlbumArtTheming.theme(forArtwork: environment.player.artwork?.data, options: presentation)
    }
}

#Preview("Player bar · Silver") {
    @Previewable @State var panel = false
    PlayerBarView(showRightPanel: $panel)
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .frame(width: 1440)
        .preferredColorScheme(.light)
}

#Preview("Player bar · Black, small window") {
    @Previewable @State var panel = false
    PlayerBarView(showRightPanel: $panel)
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .frame(width: 880)
        .preferredColorScheme(.dark)
}
