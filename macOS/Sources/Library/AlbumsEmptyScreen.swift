// AlbumsEmptyScreen — the Albums screen without an album: there is no music yet, or none of
// the songs says which album it is from, which can be looked up.
import DesignSystem
import SwiftUI
import ViewModels

struct AlbumsEmptyScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var hasSongs = false
    @State private var hasLookedUp = false

    var body: some View {
        let lookup = environment.enrichmentViewModel
        EmptyScreen(icon: LibrarySection.albums.systemImage, title: LibraryGridStrings.albumsEmpty, message: message) {
            if !hasSongs {
                AddFolderButton()
            } else if lookup.isRunning {
                progress
            } else if !hasLookedUp {
                HeaderButton(icon: "magnifyingglass", title: LibraryGridStrings.lookUpAlbums, tone: .primary) {
                    lookup.start(.details)
                }
                .accessibilityIdentifier("albums.lookUp")
            }
        }
        .task(id: environment.libraryFolders.contentMark) {
            hasSongs = await environment.enrichment.presentTrackCount(addedAfter: nil) > 0
        }
        .onChange(of: lookup.isRunning) { _, isRunning in
            // Stopped by hand, it may be started again.
            if !isRunning { hasLookedUp = lookup.progressFraction >= 1 }
        }
    }

    private var message: LocalizedStringResource {
        guard hasSongs else { return LibraryGridStrings.albumsEmptyMessage }
        return hasLookedUp && !environment.enrichmentViewModel.isRunning
            ? LibraryGridStrings.albumsNotFound
            : LibraryGridStrings.albumsUnnamed
    }

    private var progress: some View {
        let lookup = environment.enrichmentViewModel
        // Read here, so that the counter follows the view model that says when it moved.
        let count = environment.enrichment.progress
        return SettingProgress(
            title: LibraryGridStrings.lookingUpAlbums,
            counter: Text(EnrichmentStrings.count(completed: count.completed, total: count.total)),
            fraction: lookup.progressFraction,
            song: lookup.currentTrack,
            isPaused: lookup.isPaused,
            prefix: "albums.lookUp",
            onPause: { lookup.pause() },
            onResume: { lookup.resume() },
            onStop: { lookup.stop() }
        )
    }
}
