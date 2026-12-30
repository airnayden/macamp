// SongCopy — songs as words, to paste into a message, a search or an assistant.
import AppKit
import DesignSystem
import Persistence
import Services
import SwiftUI

enum SongCopy {
    /// `Vera Kordell – Causeway`, one song a line.
    static func text(_ songs: [TrackRecord]) -> String {
        songs.map { line(title: $0.displayTitle, artist: $0.artistName) }.joined(separator: "\n")
    }

    static func line(title: String, artist: String?) -> String {
        guard let artist, !artist.isEmpty else { return title }
        return "\(artist) – \(title)"
    }

    @MainActor
    static func put(_ text: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

extension TrackRef {
    /// Its title, or the name of its file.
    var shownTitle: String {
        title ?? url.deletingPathExtension().lastPathComponent
    }
}

/// The menu item that copies.
struct CopySongButton: View {
    let text: String

    var body: some View {
        Button { SongCopy.put(text) } label: {
            Label { Text(SongListStrings.copy) } icon: { Image(systemName: "doc.on.doc") }
        }
        .accessibilityIdentifier("track.action.copy")
    }
}

extension View {
    /// Lets ⌘C copy the selected songs of a list. The app has no Edit menu:
    /// `TextEditingKeyMonitor` passes the key on.
    func copiesSongs(_ songs: @escaping () -> [TrackRecord]) -> some View {
        onCopyCommand {
            let text = SongCopy.text(songs())
            return text.isEmpty ? [] : [NSItemProvider(object: text as NSString)]
        }
    }
}
