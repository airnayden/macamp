import Artwork
import Foundation
@testable import MacAMP
import Observation
import Persistence
import Services
import Testing
import ViewModels

/// The "Online album covers" switch: on until the listener turns it off, and obeyed by
/// every place that shows a cover.
@MainActor
@Suite("OnlineCoversTests")
struct OnlineCoversTests {
    @Test("on by default, and stays off once turned off")
    func defaultAndPersistence() throws {
        try withDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            #expect(settings.onlineCoversEnabled)
            settings.onlineCoversEnabled = false
            #expect(!AppSettings(defaults: defaults).onlineCoversEnabled)
        }
    }

    @Test("a change is observable, which is what reloads covers already on screen")
    func changeIsObserved() async throws {
        try await withDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            await confirmation { changed in
                withObservationTracking { _ = settings.onlineCoversEnabled } onChange: { changed() }
                settings.onlineCoversEnabled = false
            }
        }
    }

    @Test("travels with an exported profile, and an older one leaves it alone")
    func portableSettings() throws {
        try withDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            settings.onlineCoversEnabled = false
            let exported = PortableSettings(settings)
            PortableSettings().apply(to: settings)
            #expect(!settings.onlineCoversEnabled)

            settings.onlineCoversEnabled = true
            exported.apply(to: settings)
            #expect(!settings.onlineCoversEnabled)
        }
    }

    @Test("album and artist covers go online only when told to", arguments: [false, true])
    func gridsPassTheSwitchAlong(online: Bool) async throws {
        let environment = AppEnvironment.preview()
        let provider = try #require(environment.artworkProvider as? FakeArtworkProvider)
        let artist = try ArtistRepository(environment.database).insert(ArtistRecord(name: "Air", sortName: "Air"))
        let album = try AlbumRepository(environment.database)
            .insert(AlbumRecord(title: "Moon Safari", sortTitle: "Moon Safari", artistId: artist.id))
        var track = TrackRecord(filePath: "/nowhere/1.mp3", artistName: "Air", availability: .present)
        track.artistId = artist.id
        track.albumId = album.id
        track.albumTitle = album.title
        try TrackRepository(environment.database).insert(track)

        _ = await environment.artwork(for: album, maxPixel: 150, online: online)
        _ = await environment.artwork(for: artist, maxPixel: 150, online: online)

        let requests = await provider.requests
        #expect(requests.map(\.allowsNetwork) == [online, online])
        #expect(requests.allSatisfy { $0.albumKey == .init(artist: "Air", album: "Moon Safari") })
    }

    @Test("the player follows the switch, looking the current cover up again")
    func playerFollowsTheSwitch() async throws {
        try await withDefaults { defaults in
            let settings = AppSettings(defaults: defaults)
            let environment = AppEnvironment.preview()
            let provider = try #require(environment.artworkProvider as? FakeArtworkProvider)
            environment.connectOnlineCovers(settings: settings)
            environment.coordinator.setQueue([TrackRef(filePath: "/nowhere/1.mp3", artist: "Air")], startingAt: 0)
            await settle { await provider.requests.map(\.allowsNetwork) == [true] }

            settings.onlineCoversEnabled = false
            await settle { await provider.requests.last?.allowsNetwork == false }
            settings.onlineCoversEnabled = true
            await settle { await provider.requests.last?.allowsNetwork == true }

            #expect(await provider.requests.map(\.allowsNetwork) == [true, false, true])
        }
    }

    // MARK: - Fixtures

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "OnlineCoversTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    private func withDefaults(_ body: @MainActor (UserDefaults) async throws -> Void) async throws {
        let suite = "OnlineCoversTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try await body(defaults)
    }

    private func settle(_ condition: () async -> Bool) async {
        let deadline = ContinuousClock.now + .seconds(5)
        while await !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }
}
