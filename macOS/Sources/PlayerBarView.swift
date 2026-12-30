// PlayerBarView — the hi-fi pinned to the bottom of the window.
//
// One slab of metal carrying from left to right: previous, play and next in one long lit
// neon tube, a black glass with the song and its loudness wave (cover, title, artist,
// format, heart, clocks, spectrum), and shuffle, repeat, karaoke and sound in a slim tube
// above the volume. Two colours taken from the cover light the tube, the wave, the clock
// and the volume. The tube look builds the same bar out of brass, glass and walnut.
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
    var onIdentityTap: (() -> Void)?
    var onProfileTap: (() -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.colorScheme) private var scheme

    @State private var trackRecord: TrackRecord?

    var body: some View {
        GeometryReader { proxy in
            zones(PlayerBarLayout(
                width: proxy.size.width,
                showsProfile: settings.profilesEnabled,
                look: settings.designTokens.look
            ))
        }
        .frame(height: PlayerBarLayout.height)
        .frame(maxWidth: .infinity)
        .background { MetalSurface() }
        .background(alignment: .top) { castShadow }
        .designTokens(settings.designTokens)
        .followsCoverColours()
        .task(id: environment.player.currentTrack?.trackID) { trackRecord = environment.playingRecord() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.bar")
    }

    private func zones(_ layout: PlayerBarLayout) -> some View {
        HStack(spacing: layout.gap) {
            if layout.showsProfile {
                ProfileAvatarButton(action: { onProfileTap?() })
            }
            PlayerBarTransport(width: layout.transportWidth, height: layout.transportHeight)
                // With no music in the library there is nothing for them to play.
                .disabled(nav.isWelcoming)
            PlayerBarDisplay(layout: layout) {
                PlayerBarIdentity(layout: layout, trackRecord: trackRecord, onIdentityTap: onIdentityTap)
            }
            VStack(spacing: 8) {
                PlayerBarExtras()
                PlayerBarVolume()
            }
            .frame(width: layout.extrasWidth)
        }
        .padding(.horizontal, layout.edgePadding)
        .padding(.vertical, PlayerBarLayout.padding)
        .background {
            if layout.cheekWidth > 0 {
                HStack {
                    WalnutCheek().frame(width: layout.cheekWidth)
                    Spacer()
                    WalnutCheek().frame(width: layout.cheekWidth)
                }
            }
        }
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
}

extension AppEnvironment {
    /// What the library knows about the song that is playing.
    func playingRecord() -> TrackRecord? {
        guard let trackID = player.currentTrack?.trackID else { return nil }
        return try? database.writer.read { try TrackRecord.fetchOne($0, key: trackID) }
    }
}

#Preview("Player bar · Silver") {
    PlayerBarView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .frame(width: 1440)
        .preferredColorScheme(.light)
}

#Preview("Player bar · Black, small window") {
    PlayerBarView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .frame(width: 880)
        .preferredColorScheme(.dark)
}
