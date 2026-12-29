// MainWindowToolbar — the header above every screen that does not draw its own, with the
// actions that belong to the destination. Split out (like MainWindowActions) to keep the
// view file under the SwiftLint length budget.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

extension MainWindowView {
    /// A screen whose controls depend on what it has loaded brings its own header.
    var showsOwnHeader: Bool {
        nav.showsFoundSongs || nav.sidebar != .fixed(.assistant)
    }

    var contentHeader: some View {
        let destination = nav.sidebar
        return ScreenHeader(title: destinationTitle(destination)) {
            EmptyView()
        } buttons: {
            RightPanelButton()
        }
    }

    func startNewPlaylist() {
        newItemName = ""
        showNewPlaylistSheet = true
    }

    func destinationTitle(_ destination: SidebarDestination) -> String {
        switch destination {
        case let .fixed(section):
            String(localized: section.label)
        case let .folder(rootId):
            environment.libraryFolders.sidebar.path(forId: rootId)
                .map { URL(fileURLWithPath: $0).lastPathComponent }
                ?? String(localized: MacAMPStrings.sidebarAllTracks)
        case let .playlist(playlistId):
            environment.playlists.playlists
                .first(where: { $0.playlist.id == playlistId })?.playlist.name ?? ""
        }
    }
}
