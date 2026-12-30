import Foundation
import Observation
import Services

/// The online lookup of missing details: started for new songs where the setting says so, and
/// followed by the screens as it fills them in.
extension AppEnvironment {
    func connectNewSongs(settings: AppSettings) {
        let folders = libraryFolders
        newSongLookup = NewSongLookup(
            service: enrichment,
            database: database,
            isOn: { [weak settings] in settings?.autoEnrichOnImport ?? false },
            isImporting: { folders.importProgress.isImporting || !folders.launchCatchUpComplete }
        )
        newSongLookup?.start()
        observeFilledInSongs()
    }

    /// An album that was looked up belongs on the Albums screen while the rest is still being
    /// looked up, but not with every single song.
    private func observeFilledInSongs() {
        withObservationTracking {
            _ = enrichmentViewModel.changedSongs
        } onChange: { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                guard let self else { return }
                self.observeFilledInSongs()
                await self.libraryFolders.songsChanged()
            }
        }
    }
}
