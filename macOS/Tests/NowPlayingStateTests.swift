import Foundation
@testable import MacAMP
import Testing

@MainActor
@Suite("NowPlayingStateTests")
struct NowPlayingStateTests {
    private func makeDefaults() throws -> (defaults: UserDefaults, suite: String) {
        let suite = "com.example.macamp.tests.nowplaying.\(UUID().uuidString)"
        return try (#require(UserDefaults(suiteName: suite)), suite)
    }

    @Test("what the listener chose is there again after a restart")
    func remembers() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = NowPlayingState(defaults: defaults)
        #expect(state.mode == .cassette)
        #expect(state.tab == .lyrics)
        #expect(state.timeOfNight == .night)
        #expect(!state.showsCover)
        #expect(!state.showsDeck)

        state.mode = .drive
        state.tab = .tapes
        state.timeOfNight = .clock
        state.showsCover = true
        state.showsDeck = true

        let next = NowPlayingState(defaults: defaults)
        #expect(next.mode == .drive)
        #expect(next.tab == .tapes)
        #expect(next.timeOfNight == .clock)
        #expect(next.showsCover)
        #expect(next.showsDeck)
    }

    @Test("a value from some other version falls back instead of failing")
    func ignoresUnknownValues() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("hologram", forKey: "com.example.macamp.nowPlaying.mode")

        #expect(NowPlayingState(defaults: defaults).mode == .cassette)
    }

    @Test("the controls go away when nobody moves the pointer, and come back when somebody does")
    func sleepsAndWakes() async throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = NowPlayingState(defaults: defaults, patience: .milliseconds(80))

        state.stir()
        #expect(state.isAwake)
        try await wait { !state.isAwake }

        state.stir()
        #expect(state.isAwake)
        try await wait { !state.isAwake }
    }

    @Test("an open menu keeps the controls where they are")
    func staysWhileBusy() async throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = NowPlayingState(defaults: defaults, patience: .milliseconds(60))
        var isMenuOpen = true
        state.isBusy = { isMenuOpen }

        state.stir()
        state.doze()
        try await Task.sleep(for: .milliseconds(300))
        #expect(state.isAwake)

        isMenuOpen = false
        try await wait { !state.isAwake }
    }

    @Test("the pointer leaving the window puts them away at once")
    func dozes() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = NowPlayingState(defaults: defaults)

        state.stir()
        state.doze()

        #expect(!state.isAwake)
    }

    @Test("only Night drive ever hides the controls")
    func onlyInNightDrive() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let nav = NavigationModel(
            store: SidebarSelectionStore(profileId: 1, suiteName: suite),
            nowPlaying: NowPlayingState(defaults: defaults)
        )
        nav.showNowPlayingOverlay = true
        nav.nowPlaying.doze()

        nav.nowPlaying.mode = .cassette
        #expect(nav.nowPlayingShowsControls)
        nav.nowPlaying.mode = .drive
        #expect(!nav.nowPlayingShowsControls)
        nav.showNowPlayingOverlay = false
        #expect(nav.nowPlayingShowsControls)
    }

    @Test("an artist or an album from the full player opens its screen and closes the player")
    func leavesForAPage() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let nav = NavigationModel(
            store: SidebarSelectionStore(profileId: 1, suiteName: suite),
            nowPlaying: NowPlayingState(defaults: defaults)
        )
        nav.showNowPlayingOverlay = true
        nav.openArtist(6)
        #expect(nav.sidebar == .fixed(.artists))
        #expect(nav.artistDetail == 6)
        #expect(!nav.showNowPlayingOverlay)

        nav.showNowPlayingOverlay = true
        nav.openAlbum(4)
        #expect(nav.sidebar == .fixed(.albums))
        #expect(nav.pickedAlbum == 4)
        #expect(!nav.showNowPlayingOverlay)
    }

    @Test("following the clock gives dawn, sunset and night")
    func clock() {
        #expect((0 ..< 24).map { TimeOfNight.clock.scene(hour: $0) } == Array(repeating: .night, count: 5)
            + Array(repeating: .dawn, count: 4) + Array(repeating: .night, count: 8)
            + Array(repeating: .sunset, count: 4) + Array(repeating: .night, count: 3))
        #expect(TimeOfNight.dawn.scene(hour: 23) == .dawn)
    }

    private func wait(until isDone: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !isDone(), ContinuousClock.now < end {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(isDone())
    }
}
