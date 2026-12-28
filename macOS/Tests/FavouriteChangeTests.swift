import Foundation
@testable import MacAMP
import Persistence
import Testing

/// Every heart for a song has to agree, wherever it was pressed.
@MainActor
@Suite("FavouriteChangeTests")
struct FavouriteChangeTests {
    @Test("a press is written first and announced after, with the new value")
    func announcesAfterWriting() async throws {
        let environment = AppEnvironment.preview()
        let track = try await insertTrack(in: environment)
        let trackId = try #require(track.id)
        let actions = TrackRowActions(environment: environment)

        for wasFavourite in [false, true] {
            let change = try await nextChange(in: environment) {
                actions.toggleFavourite(track, wasFavourite: wasFavourite)
            }
            #expect(change.trackIds == [trackId])
            #expect(change.isFavourite == !wasFavourite)
            #expect(change.profileId == actions.activeProfileId)
            // Already in the database when the announcement arrives, so a list may reload.
            let stored = try TrackRepository(environment.database)
                .favouriteTrackIDs(profileId: actions.activeProfileId)
            #expect(stored.contains(trackId) == !wasFavourite)
        }
    }

    @Test("the value on screen wins over a flip of the stored one")
    func writesWhatTheListenerSaw() async throws {
        let environment = AppEnvironment.preview()
        let track = try await insertTrack(in: environment)
        let trackId = try #require(track.id)
        let actions = TrackRowActions(environment: environment)

        // Two hearts for one song, both still empty when they are pressed.
        for _ in 0 ..< 2 {
            _ = try await nextChange(in: environment) {
                actions.toggleFavourite(track, wasFavourite: false)
            }
        }
        let stored = try TrackRepository(environment.database)
            .favouriteTrackIDs(profileId: actions.activeProfileId)
        #expect(stored == [trackId])
    }

    private func insertTrack(in environment: AppEnvironment) async throws -> TrackRecord {
        try await TrackRepository(environment.database)
            .insert(TrackRecord(filePath: "/nowhere/1.mp3", title: "One", availability: .present))
    }

    private func nextChange(
        in environment: AppEnvironment,
        after action: @escaping () -> Void
    ) async throws -> FavouriteChange {
        let center = NotificationCenter.default
        var token: (any NSObjectProtocol)?
        defer { token.map(center.removeObserver) }
        return await withCheckedContinuation { continuation in
            token = center.addObserver(forName: .favouritesDidChange, object: environment, queue: nil) { note in
                if let change = FavouriteChange(note) { continuation.resume(returning: change) }
            }
            action()
        }
    }
}
