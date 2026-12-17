// PlaylistImportFlow — the one way the macOS shell imports a playlist file.
//
// The playlists pane's Import button and the main-window toolbar both start here,
// so every entry point offers every format (m3u / m3u8 / pls / JSPF) and reports
// unmatched entries the same way. The report itself is not this flow's job:
// `PlaylistsView` presents its sheet whenever ``PlaylistImportExportViewModel``
// holds unresolved entries, whichever button started the import.
import Foundation
import os
import Persistence
import ViewModels

@MainActor
enum PlaylistImportFlow {
    /// Asks for a playlist file, then imports it into a new playlist and reloads the
    /// playlist list. Cancelling the panel does nothing; `onFailure` runs only when
    /// the chosen file could not be read or imported.
    static func start(in environment: AppEnvironment, onFailure: @escaping @MainActor () -> Void) {
        guard let url = PlaylistFilePanels.chooseImportFile() else { return }
        Task {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            do {
                _ = try await environment.playlistImportExport.importPlaylist(
                    from: url,
                    profileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID
                )
            } catch {
                log.error("playlist import failed: \(error, privacy: .public)")
                onFailure()
                return
            }
            try? await environment.playlists.loadInitialPlaylists()
        }
    }

    private static let log = Logger(subsystem: "si.macamp.MacAMP", category: "playlist-import")
}
