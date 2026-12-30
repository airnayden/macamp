// FavouriteSongs — which songs have a heart, the same for every heart on screen.
import Observation
import Persistence

@MainActor
@Observable
final class FavouriteSongs {
    private(set) var ids: Set<Int64> = []

    @ObservationIgnored private let repository: TrackRepository
    @ObservationIgnored private let profileId: Int64

    init(repository: TrackRepository, profileId: Int64) {
        self.repository = repository
        self.profileId = profileId
    }

    func load() async {
        let repository = repository
        let profileId = profileId
        let found = await Task.detached { try? repository.favouriteTrackIDs(profileId: profileId) }.value
        if let found { ids = found }
    }

    func contains(_ trackId: Int64?) -> Bool {
        trackId.map(ids.contains) ?? false
    }

    /// The heart changes at once; if the write fails it changes back.
    func toggle(_ trackId: Int64) {
        let isFavourite = !ids.contains(trackId)
        set(trackId, isFavourite)
        Task {
            do {
                try await repository.setFavourite(profileId: profileId, trackId: trackId, isFavourite: isFavourite)
            } catch {
                set(trackId, !isFavourite)
            }
        }
    }

    private func set(_ trackId: Int64, _ isFavourite: Bool) {
        if isFavourite { ids.insert(trackId) } else { ids.remove(trackId) }
    }
}
