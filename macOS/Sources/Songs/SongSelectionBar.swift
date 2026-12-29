import DesignSystem
import Persistence
import SwiftUI

/// A strip of metal at the foot of the list with what can be done to the selected songs.
struct SongSelectionBar<PlaylistItems: View>: View {
    let count: Int
    let onPlayNext: () -> Void
    let onEditTags: () -> Void
    /// `nil` when none of the songs can have a karaoke version made.
    let onMakeKaraoke: (() -> Void)?
    let onClear: () -> Void
    @ViewBuilder let playlistItems: PlaylistItems

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: SongListStrings.selected(count))
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("songs.selection.count")
            ViewThatFits(in: .horizontal) {
                keys(showsWords: true)
                keys(showsWords: false)
            }
            .layoutPriority(1)
            Button(action: onClear) {
                Text(SongListStrings.clearSelection)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .frame(height: 38)
                    .padding(.horizontal, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .accessibilityIdentifier("songs.selection.clear")
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .frame(height: 58)
        .background { MetalSurface().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
        .shadow(color: .black.opacity(scheme == .dark ? 0.6 : 0.22), radius: 14, y: 8)
        .padding(.horizontal, 10)
        .padding(.bottom, 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("songs.selection")
    }

    private func keys(showsWords: Bool) -> some View {
        HStack(spacing: 10) {
            key("text.insert", SongListStrings.playNext, showsWords, action: onPlayNext)
            Menu {
                playlistItems
            } label: {
                face("plus", SongListStrings.addToPlaylist, showsWords)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(HiFiKeyStyle())
            .fixedSize()
            .help(Text(SongListStrings.addToPlaylist))
            .pointingHandCursor()
            key("tag", SongListStrings.editTags, showsWords, action: onEditTags)
            if let onMakeKaraoke {
                key("music.mic", SongListStrings.makeKaraoke, showsWords, action: onMakeKaraoke)
            }
        }
    }

    private func key(
        _ icon: String,
        _ title: LocalizedStringResource,
        _ showsWords: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { face(icon, title, showsWords) }
            .buttonStyle(HiFiKeyStyle())
            .fixedSize()
            .help(Text(title))
            .accessibilityLabel(Text(title))
            .pointingHandCursor()
    }

    private func face(_ icon: String, _ title: LocalizedStringResource, _ showsWords: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold))
            if showsWords { Text(title).lineLimit(1) }
        }
        .font(.system(size: 13, weight: .semibold))
        .padding(.horizontal, 13)
    }
}
