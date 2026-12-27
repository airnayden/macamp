import Artwork
import Foundation
import Observation

/// Album covers from the internet: where they are kept, and the player's side of the
/// Settings switch. The album and artist screens pass the switch along themselves, see
/// `LibraryArtwork.swift`.
extension AppEnvironment {
    private static let onlineCoverCacheBytes = 200 * 1024 * 1024

    static func makeOnlineCoverFinder() -> OnlineCoverFinder {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        let cache = caches.flatMap {
            try? ArtworkCache(
                directory: $0.appendingPathComponent("MacAMP/OnlineCovers", isDirectory: true),
                maxByteSize: onlineCoverCacheBytes
            )
        }
        // Ephemeral: no cookies or browsing cache kept for the cover servers.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        return OnlineCoverFinder(
            network: URLSessionNetworkFetcher(session: URLSession(configuration: configuration)),
            cache: cache
        )
    }

    /// Applies the stored switch to the player and re-applies it on change.
    func connectOnlineCovers(settings: AppSettings) {
        player.setArtworkNetworkAllowed(settings.onlineCoversEnabled)
        withObservationTracking {
            _ = settings.onlineCoversEnabled
        } onChange: { [weak self, weak settings] in
            Task { @MainActor in
                guard let self, let settings else { return }
                self.connectOnlineCovers(settings: settings)
            }
        }
    }
}
