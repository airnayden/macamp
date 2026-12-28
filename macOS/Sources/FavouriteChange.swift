// FavouriteChange — tells every heart on screen that one of them was pressed.
//
// The lists each keep their own copy of which songs are favourites, loaded when they
// open. That was enough while a song had one heart on screen. The player bar shows the
// playing song's heart beside the list the song is in, so a press on either has to
// reach the other.
import Foundation
import SwiftUI

/// Songs whose favourite flag was just written for one profile.
struct FavouriteChange {
    let profileId: Int64
    let trackIds: Set<Int64>
    let isFavourite: Bool
}

extension FavouriteChange {
    fileprivate static let key = "change"

    /// The change a `.favouritesDidChange` notification carries.
    init?(_ notification: Notification) {
        guard let change = notification.userInfo?[Self.key] as? FavouriteChange else { return nil }
        self = change
    }
}

extension AppEnvironment {
    /// Announces a write that has landed, so a listener may read it back at once.
    func announceFavourites(_ change: FavouriteChange) {
        NotificationCenter.default.post(
            name: .favouritesDidChange,
            object: self,
            userInfo: [FavouriteChange.key: change]
        )
    }
}

extension Notification.Name {
    static let favouritesDidChange = Notification.Name("MacAMP.favouritesDidChange")
}

extension View {
    /// Runs `action` when a favourite of the active profile changes anywhere in the app.
    func onFavouriteChange(
        in environment: AppEnvironment,
        perform action: @escaping (FavouriteChange) -> Void
    ) -> some View {
        onReceive(NotificationCenter.default.publisher(for: .favouritesDidChange, object: environment)) { note in
            guard let change = FavouriteChange(note),
                  change.profileId == TrackRowActions(environment: environment).activeProfileId
            else { return }
            action(change)
        }
    }
}
