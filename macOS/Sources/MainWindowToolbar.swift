// MainWindowToolbar — the header above every screen that does not draw its own, with the
// actions that belong to the destination. Split out (like MainWindowActions) to keep the
// view file under the SwiftLint length budget.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

extension MainWindowView {
    /// The song list, a folder and the search results carry controls that depend on what
    /// they have loaded, so they bring their own header.
    var showsOwnHeader: Bool {
        isSearchActive || nav.sidebar.showsLibraryBrowser
    }

    var contentHeader: some View {
        let destination = nav.sidebar
        return ScreenHeader(title: destinationTitle(destination)) {
            EmptyView()
        } buttons: {
            if destination == .fixed(.playlists) {
                HeaderButton(
                    icon: "square.and.arrow.down",
                    title: MacAMPStrings.helpImportPlaylist,
                    isIconOnly: true
                ) {
                    PlaylistImportFlow.start(in: environment) {
                        importError = String(localized: MacAMPStrings.playlistImportFailed)
                    }
                }
                HeaderButton(
                    icon: "plus",
                    title: MacAMPStrings.helpNewPlaylist,
                    isIconOnly: true,
                    action: startNewPlaylist
                )
            }
            if destination == .fixed(.downloads) {
                HeaderButton(icon: "plus", title: MacAMPStrings.downloadsPasteOpenHelp, isIconOnly: true) {
                    nav.showDownloadsPasteSheet = true
                }
                .accessibilityIdentifier("downloads.addButton")
            }
            if case let .playlist(playlistId) = destination {
                if let record = playlistRecord(playlistId) {
                    PlaylistOrganizeMenu(playlist: record, trackSource: .loadedDetail)
                        .menuStyle(.button)
                        .menuIndicator(.hidden)
                        .labelStyle(.iconOnly)
                        .buttonStyle(HiFiControlStyle(isIconOnly: true))
                        .fixedSize()
                        .help(AIActionStrings.organize)
                        .pointingHandCursor()
                }
                HeaderButton(
                    icon: "square.and.arrow.up",
                    title: MacAMPStrings.helpExportPlaylist,
                    isIconOnly: true
                ) {
                    exportPlaylistId = playlistId
                }
            }
            RightPanelButton()
        }
    }

    func startNewPlaylist() {
        newItemName = ""
        showNewPlaylistSheet = true
    }

    /// The record behind a `.playlist` destination, from the sidebar's already-loaded
    /// page. `nil` while that page is still in flight, which is also exactly when the
    /// detail view has no membership to organize.
    func playlistRecord(_ playlistId: Int64) -> PlaylistRecord? {
        environment.playlists.playlists.first { $0.playlist.id == playlistId }?.playlist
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
