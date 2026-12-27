// OnlinePanes — the Online preferences pane.
//
// Controls what MacAMP fetches from the internet: song/artist/album info
// (MusicBrainz + Wikipedia), lyrics (LRCLIB) and album covers (iTunes). The first two
// default On, covers Off; all persist in the shared `AppSettings` store. The shell
// honors them at the fetch call sites (Info/Lyrics panels, the album/artist screens
// and the player) rather than changing PlayerCore services. Copy resolves through
// `PreferencesStrings`.
import SwiftUI

// MARK: - Online

/// Toggles for internet-backed song/artist/album info, lyrics and album covers.
struct OnlinePreferencesPane: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        PreferencePane(
            icon: "globe",
            title: PreferencesStrings.tabOnline,
            subtitle: PreferencesStrings.onlineSubtitle
        ) {
            Section {
                Toggle(isOn: $settings.onlineDataEnabled) {
                    Text(PreferencesStrings.onlineData)
                }
                PreferenceCaption(text: PreferencesStrings.onlineDataCaption)
            }
            Section {
                Toggle(isOn: $settings.onlineLyricsEnabled) {
                    Text(PreferencesStrings.onlineLyrics)
                }
                PreferenceCaption(text: PreferencesStrings.onlineLyricsCaption)
            }
            Section {
                Toggle(isOn: $settings.onlineCoversEnabled) {
                    Text(PreferencesStrings.onlineCovers)
                }
                .accessibilityIdentifier("preferences.online.covers")
                PreferenceCaption(text: PreferencesStrings.onlineCoversCaption)
            }
        }
    }
}

#Preview("Online") {
    OnlinePreferencesPane()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .designTokens(.standard)
}
