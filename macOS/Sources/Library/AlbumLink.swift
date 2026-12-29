import DesignSystem
import SwiftUI

/// An album's name that opens the album.
struct AlbumLink: View {
    let title: String
    /// `nil` for a song whose album MacAMP only knows by name.
    let albumId: Int64?

    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        if let albumId {
            Button { nav.openAlbum(albumId) } label: {
                Text(verbatim: title)
                    .fontWeight(.semibold)
                    .underline(isHovered)
                    .foregroundStyle((isHovered ? tokens.hifi.text : tokens.hifi.gold).resolve(scheme))
                    .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .pointingHandCursor()
            .help(Text(verbatim: title))
        } else {
            Text(verbatim: title).foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        }
    }
}
