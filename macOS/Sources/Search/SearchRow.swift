// SearchRow — a row of the search panel: a picture, a name, what stands under it, and at
// the end what the row is or does.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct SearchRow: View {
    let choice: SearchChoice
    let isPicked: Bool
    let sheets: SongSheets
    /// The pointer came over the row.
    let onPick: () -> Void
    let onChoose: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    static let height: CGFloat = 46

    var body: some View {
        if case let .song(track) = choice.kind {
            row.contextMenu { SongMenu(songs: [track], sheets: sheets, onPlay: onChoose, extra: {}) }
        } else {
            row
        }
    }

    private var row: some View {
        Button(action: onChoose) {
            HStack(spacing: 13) {
                picture.frame(width: SongColumns.coverSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: words.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle((isPicked ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                    if let detail = words.detail, !detail.isEmpty {
                        Text(verbatim: detail)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let end = words.end {
                    Text(verbatim: end)
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(tokens.hifi.label.resolve(scheme))
                        .fixedSize()
                }
            }
            .padding(.horizontal, 12)
            .frame(height: Self.height)
            .background {
                if isPicked {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tokens.hifi.gold.resolve(scheme).opacity(scheme == .dark ? 0.2 : 0.16))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { if $0 { onPick() } }
        .pointingHandCursor()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityIdentifier("search.\(choice.id)")
    }

    @ViewBuilder
    private var picture: some View {
        switch choice.kind {
        case let .song(track): SongPicture(track: track)
        case let .line(hit): SongPicture(track: hit.track)
        case let .artist(artist): ArtistFace(artist: artist, size: 34)
        case let .album(album, _): AlbumFace(album: album, size: 34)
        case let .playlist(playlist): TapeIcon(label: .label(forPlaylist: playlist.id), width: 34)
        case .command:
            Image(systemName: "arrow.right")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
        }
    }

    private struct Words {
        let title: String
        var detail: String?
        var end: String?
    }

    private var words: Words {
        switch choice.kind {
        case let .song(track):
            Words(title: name(of: track), detail: track.artistName, end: track.duration.map(SongWaveGeometry.clock))
        case let .artist(artist):
            Words(title: artist.name ?? "", end: String(localized: SearchStrings.artist))
        case let .album(album, artist):
            Words(title: album.title ?? "", detail: artist, end: String(localized: SearchStrings.album))
        case let .playlist(playlist):
            Words(title: playlist.name, end: String(localized: SearchStrings.playlistKind))
        case let .line(hit):
            Words(
                title: hit.line.trimmingCharacters(in: .whitespaces),
                detail: source(of: hit.track),
                end: String(localized: hit.time == nil ? MacAMPStrings.menuPlay : SearchStrings.playFromHere)
            )
        case let .command(command):
            Words(title: command.title, detail: command.detail)
        }
    }

    private func name(of track: TrackRecord) -> String {
        track.title ?? (track.filePath as NSString).lastPathComponent
    }

    private func source(of track: TrackRecord) -> String {
        guard let artist = track.artistName, !artist.isEmpty else { return name(of: track) }
        return String(localized: SearchStrings.song(name(of: track), by: artist))
    }
}

/// What a group of results has in common, and at its end what can be done with all of them.
struct SearchHeading<Link: View>: View {
    let kind: SearchGroup.Kind
    @ViewBuilder let link: Link

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tokens.hifi.label.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            link
        }
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private var title: LocalizedStringResource {
        switch kind {
        case .songs: SearchStrings.songs
        case .places: SearchStrings.places
        case .lyrics: SearchStrings.inLyrics
        case .commands: SearchStrings.doSomething
        }
    }
}

/// Opens the found songs as a list, where several can be picked, dragged and sorted out.
struct SearchListLink: View {
    let hasMore: Bool
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(hasMore ? SearchStrings.showAll : SearchStrings.showList)
                .font(.system(size: 13, weight: .semibold))
                .underline(isHovered)
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .accessibilityIdentifier("search.showList")
    }
}
