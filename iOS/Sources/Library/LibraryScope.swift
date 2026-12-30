import Foundation

/// The three ways to look at the library.
enum LibraryScope: String, CaseIterable, Identifiable {
    case songs, albums, artists

    var id: String {
        rawValue
    }

    var label: LocalizedStringResource {
        switch self {
        case .songs: MacAMPStrings.libraryScopeSongs
        case .albums: MacAMPStrings.libraryScopeAlbums
        case .artists: MacAMPStrings.libraryScopeArtists
        }
    }
}
