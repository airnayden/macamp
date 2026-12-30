// CoverTiles — an album and an artist as they stand in the library and on each other's pages.
import DesignSystem
import Persistence
import SwiftUI

enum CoverGrid {
    /// Two beside each other on a phone, as many as fit on an iPad.
    static let columns = [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16, alignment: .top)]
}

/// The cover of an album, or one from an artist's albums.
struct RecordCover: View {
    enum Subject { case album(AlbumRecord), artist(ArtistRecord) }

    let record: Subject
    /// `nil` takes all the width there is.
    var side: CGFloat?
    var cornerRadius: CGFloat = 6

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.displayScale) private var scale
    @State private var image: CGImage?

    var body: some View {
        CoverFace(image: image, side: side, cornerRadius: cornerRadius)
            .task(id: LoadKey(id: id, revision: environment.libraryRevision)) {
                let pixels = (side ?? 200) * scale
                let found = switch record {
                case let .album(album): await environment.artwork(for: album, maxPixel: pixels, online: false)
                case let .artist(artist): await environment.artwork(for: artist, maxPixel: pixels, online: false)
                }
                if !Task.isCancelled { image = found }
            }
    }

    private struct LoadKey: Hashable {
        let id: Int64?
        let revision: Int
    }

    private var id: Int64? {
        switch record {
        case let .album(album): album.id
        case let .artist(artist): artist.id
        }
    }
}

struct AlbumTile: View {
    let album: AlbumRecord
    var detail: String?
    var side: CGFloat?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecordCover(record: .album(album), side: side)
                .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.2), radius: 7, y: 4)
                .padding(.bottom, 8)
            Text(verbatim: album.shownTitle)
                .modifier(SongTitleWords())
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            if let detail {
                Text(verbatim: detail)
                    .words(14)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .lineLimit(1)
        .frame(width: side, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ArtistRow: View {
    let artist: ArtistRecord
    let albums: Int

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            RecordCover(record: .artist(artist), side: 52, cornerRadius: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: artist.shownName)
                    .modifier(SongTitleWords())
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Text(verbatim: SongCountStrings.albums(albums))
                    .words(14)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, ScreenLayout.edge)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension AlbumRecord {
    var shownTitle: String {
        title ?? String(localized: MacAMPStrings.unknownTitle)
    }
}

extension ArtistRecord {
    var shownName: String {
        name ?? sortName
    }
}
