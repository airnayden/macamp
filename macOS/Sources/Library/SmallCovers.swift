// SmallCovers — the picture of an artist or an album at the start of a row.
import DesignSystem
import Persistence
import SwiftUI

/// Round, because an artist is a person and not a record. The picture is the cover of one of
/// their albums.
struct ArtistFace: View {
    let artist: ArtistRecord?
    var size: CGFloat = 34

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        SmallCover(id: artist?.id, icon: "person.fill", shape: Circle(), size: size) { online in
            guard let artist else { return nil }
            return await environment.artwork(for: artist, maxPixel: size * 2, online: online)
        }
    }
}

struct AlbumFace: View {
    let album: AlbumRecord
    var size: CGFloat = SongColumns.coverSize

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        SmallCover(
            id: album.id,
            icon: "square.stack",
            shape: RoundedRectangle(cornerRadius: 4, style: .continuous),
            size: size
        ) { online in
            await environment.artwork(for: album, maxPixel: size * 2, online: online)
        }
    }
}

private struct SmallCover<Outline: InsettableShape>: View {
    let id: Int64?
    let icon: String
    let shape: Outline
    let size: CGFloat
    let load: (_ online: Bool) async -> CGImage?

    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var picture: CGImage?

    var body: some View {
        shape
            .fill(tokens.hifi.panel.resolve(scheme))
            .overlay {
                if let picture {
                    Image(decorative: picture, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: icon)
                        .font(.system(size: size * 0.38))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1) }
            .frame(width: size, height: size)
            .task(id: LoadKey(id: id, online: settings.onlineCoversEnabled)) {
                let found = await load(settings.onlineCoversEnabled)
                guard !Task.isCancelled else { return }
                picture = found
            }
    }

    private struct LoadKey: Hashable {
        let id: Int64?
        let online: Bool
    }
}
