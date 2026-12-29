// NowPlayingLyrics — the words of the song, large, with the line being sung lit up.
import SwiftUI

struct NowPlayingLyrics: View {
    let size: CGFloat

    var body: some View {
        SongLyrics(size: size, inset: 26, identifier: "nowPlaying.lyrics")
    }
}
