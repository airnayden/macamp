import DesignSystem
import Persistence
import SwiftUI

/// The small cover of a song.
struct SongPicture: View {
    /// `nil` shows the note that stands for a song without a cover.
    let track: TrackRecord?
    var side: CGFloat = 44

    @Environment(AppEnvironment.self) private var environment
    @State private var loaded: CGImage?

    /// Sharp on every iPhone at the size a row shows it.
    private static let pixels = 150

    var body: some View {
        CoverFace(image: loaded ?? key.flatMap(environment.songCovers.cached), side: side)
            .task(id: LoadKey(key: key, modified: track?.mtime, revision: environment.libraryRevision)) { await load() }
    }

    private var key: SongCoverStore.Key? {
        track.map(SongCoverStore.Key.init)
    }

    private struct LoadKey: Hashable {
        let key: SongCoverStore.Key?
        /// Editing a song's tags rewrites its file, and its cover may be another one.
        let modified: Double?
        let revision: Int
    }

    private func load() async {
        guard let track, let key else {
            loaded = nil
            return
        }
        if environment.songCovers.cached(key) == nil {
            // A row that is only flying past never gets as far as reading a file.
            try? await Task.sleep(for: .milliseconds(90))
            guard !Task.isCancelled else { return }
        }
        let image = await environment.songCover(
            for: track,
            maxPixel: Self.pixels,
            revision: environment.libraryRevision,
            online: false
        )
        guard !Task.isCancelled else { return }
        loaded = image
    }
}

/// A square cover, or a note where there is none.
struct CoverFace: View {
    let image: CGImage?
    /// `nil` takes all the width there is.
    let side: CGFloat?
    var cornerRadius: CGFloat = 4

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    tokens.hifi.panel.resolve(scheme).opacity(0.85)
                    Image(systemName: "music.note")
                        .font(.system(size: (side ?? 110) * 0.34))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1) }
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}
