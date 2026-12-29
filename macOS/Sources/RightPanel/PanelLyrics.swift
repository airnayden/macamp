// PanelLyrics — the words of the playing song beside whatever screen is open.
//
// The Lyrics screen can point it at another song. That song is not playing, so its words
// stand still, and they are all the panel shows: the screen itself says whose they are.
import DesignSystem
import Lyrics
import Services
import SwiftUI
import ViewModels

struct PanelLyrics: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    /// The window disables the panel while it is out of sight.
    @Environment(\.isEnabled) private var isEnabled

    static let size: CGFloat = 15.5

    var body: some View {
        // Not a `Group`: that would start the clock behind it anew with every change of what is
        // shown, and with it a lookup that failed, over and over.
        ZStack {
            if let previewTrack {
                preview(previewTrack)
            } else {
                SongLyrics(size: Self.size, inset: PanelMetrics.inset, identifier: "lyrics")
            }
        }
        // The full player covers this panel and keeps a finer time of its own.
        .background { LyricsClock(isRunning: isEnabled && !nav.showNowPlayingOverlay, interval: 0.25) }
        .onChange(of: isPreviewPlaying, initial: true) { _, isPlaying in
            if isPlaying { environment.lyricsBrowser.clearPreview() }
        }
        // Leaving the Lyrics screen puts the preview away. Asked on appearing as well: this
        // view is gone while another tab is open, and the screen may have changed since.
        .onChange(of: nav.sidebar == .fixed(.lyrics), initial: true) { _, isBrowsing in
            guard !isBrowsing, environment.lyricsBrowser.previewTrack != nil else { return }
            environment.lyricsBrowser.clearPreview()
        }
    }

    /// `nil` for the song that is playing: its words are better followed than read.
    private var previewTrack: TrackRef? {
        isPreviewPlaying ? nil : environment.lyricsBrowser.previewTrack
    }

    private var isPreviewPlaying: Bool {
        guard let preview = environment.lyricsBrowser.previewTrack else { return false }
        return preview.trackID != nil && preview.trackID == environment.player.currentTrack?.trackID
    }

    /// One `Text` out of one read of the lines. A row per line that reads the live lines
    /// again crashes when a newer answer turns out shorter.
    @ViewBuilder
    private func preview(_ track: TrackRef) -> some View {
        let model = environment.lyricsBrowser.previewLyrics
        let words = model.lines.isEmpty ? model.untimedText : model.lines.map(\.text).joined(separator: "\n")
        if model.isLoading {
            LyricsLookupProgress(identifier: "lyrics")
        } else if words.isEmpty {
            NoLyrics(model: model, identifier: "lyrics") {
                environment.lyricsBrowser.select(track, options: .online)
            }
            .padding(.horizontal, PanelMetrics.inset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            StillLyrics(text: words, size: Self.size, inset: PanelMetrics.inset)
        }
    }
}
