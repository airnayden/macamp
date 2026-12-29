import Observation
import Persistence
import ViewModels

/// What the song lists show about a song that is not part of the song itself: the
/// profile's heart, how often it was played, and whether it has lyrics.
///
/// One per list. A row is handed plain values out of it and never reads it.
@MainActor
@Observable
final class SongMarks {
    let facts = SongFactsModel()
    private(set) var favourites: Set<Int64> = []

    /// Reads the profile's hearts and points the counts at the same profile.
    func load(_ environment: AppEnvironment) async {
        let profileId = TrackRowActions(environment: environment).activeProfileId
        let repository = TrackRepository(environment.database)
        facts.configure(repository: repository, profileId: profileId)
        let found = await (try? Task.detached { try repository.favouriteTrackIDs(profileId: profileId) }.value) ?? []
        guard !Task.isCancelled, found != favourites else { return }
        favourites = found
    }

    func isFavourite(_ track: TrackRecord) -> Bool {
        track.id.map(favourites.contains) ?? false
    }

    /// Flips the heart at once; the write follows.
    func toggleFavourite(_ track: TrackRecord, in environment: AppEnvironment) {
        guard let id = track.id else { return }
        let was = favourites.contains(id)
        apply([id], isFavourite: !was)
        TrackRowActions(environment: environment).toggleFavourite(track, wasFavourite: was)
    }

    /// Takes over a change made anywhere in the app.
    func apply(_ ids: Set<Int64>, isFavourite: Bool) {
        let updated = isFavourite ? favourites.union(ids) : favourites.subtracting(ids)
        if updated != favourites { favourites = updated }
    }
}
