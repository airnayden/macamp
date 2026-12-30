import Foundation
@testable import MacAMP
import Persistence
import Services
import Testing
import ViewModels

/// Everything that opens over a screen or in its place, and leads back to it.
@Suite("Detours, reviews and the welcome")
@MainActor
struct DetourTests {
    private let nav: NavigationModel

    init() throws {
        let suite = "detour-tests-\(UUID().uuidString)"
        nav = try NavigationModel(
            store: SidebarSelectionStore(profileId: 7, suiteName: suite),
            nowPlaying: NowPlayingState(defaults: #require(UserDefaults(suiteName: suite)))
        )
        nav.sidebar = .fixed(.albums)
    }

    // MARK: Settings and Sound

    @Test("Settings stand in for the screen without changing what was chosen")
    func openAndClose() {
        nav.openSettings()
        #expect(nav.isInSettings)
        #expect(nav.detour == .settings(.general))
        #expect(!nav.isShowing(.fixed(.albums)))
        #expect(nav.sidebar == .fixed(.albums))

        nav.closeDetour()
        #expect(nav.detour == nil)
        #expect(nav.isShowing(.fixed(.albums)))
        #expect(!nav.showNowPlayingOverlay)
    }

    @Test("asking for Settings again stays on the page that is open")
    func stayOnThePage() {
        nav.openSettings(.karaoke)
        nav.openSettings()
        #expect(nav.detour == .settings(.karaoke))
    }

    @Test("a setting that was looked for is shown on its own page")
    func soughtSetting() {
        nav.isSearchOpen = true
        nav.openSetting(.language)
        #expect(nav.detour == .settings(.general))
        #expect(nav.soughtSetting == Setting.language.id)
        #expect(!nav.isSearchOpen)
    }

    @Test("closing leads back to the full player when it was opened from there")
    func backToThePlayer() {
        nav.showNowPlayingOverlay = true
        nav.openSound()
        #expect(!nav.showNowPlayingOverlay)
        // From one detour to the next, the way back stays the same.
        nav.openSettings(.playback)

        nav.closeDetour()
        #expect(nav.showNowPlayingOverlay)
    }

    @Test("leaving for another screen does not bring the full player back")
    func leaving() {
        nav.showNowPlayingOverlay = true
        nav.openSound()
        nav.leaveDetour()
        #expect(nav.detour == nil)
        #expect(!nav.showNowPlayingOverlay)

        nav.openSound()
        nav.closeDetour()
        #expect(!nav.showNowPlayingOverlay)
    }

    @Test("Settings stay open when the screen behind them goes away")
    func screenBehindGone() {
        nav.sidebar = .fixed(.karaoke)
        nav.showNowPlayingOverlay = true
        nav.openSettings(.karaoke)
        nav.reconcileKaraoke(available: false)
        #expect(nav.detour == .settings(.karaoke))
        #expect(nav.sidebar == .fixed(.allTracks))

        nav.closeDetour()
        #expect(nav.showNowPlayingOverlay)
    }

    @Test("the Sound key opens and closes, but over the full player it always opens")
    func soundKey() {
        nav.toggleSound()
        #expect(nav.detour == .sound)
        nav.toggleSound()
        #expect(nav.detour == nil)

        nav.openSound()
        nav.showNowPlayingOverlay = true
        nav.toggleSound()
        #expect(nav.detour == .sound)
        #expect(!nav.showNowPlayingOverlay)
    }

    // MARK: Looking at suggestions

    @Test("suggestions in line are shown one after the other, and closing drops the rest")
    func reviewQueue() {
        let all = (1 ... 3).map { HygieneFixtures.organize(playlistId: $0, proposedTrackIds: [1]) }
        var line = Array(all.dropFirst())
        nav.openSettings()
        nav.review(all[0]) { line.isEmpty ? nil : line.removeFirst() }
        #expect(nav.detour == nil)
        #expect(nav.pendingProposal?.id == all[0].id)

        nav.finishReview()
        #expect(nav.pendingProposal?.id == all[1].id)

        nav.closeReview()
        #expect(nav.pendingProposal == nil)
        nav.finishReview()
        #expect(nav.pendingProposal == nil)
        #expect(line.count == 1)
    }

    @Test("another suggestion opened in between ends the line")
    func reviewInBetween() {
        let all = (1 ... 3).map { HygieneFixtures.organize(playlistId: $0, proposedTrackIds: [1]) }
        nav.review(all[0]) { all[1] }
        nav.review(all[2])
        nav.finishReview()
        #expect(nav.pendingProposal == nil)
    }

    // MARK: Who is listening

    @Test("Settings can ask for one listener, and a plain question forgets that again")
    func listenerRequest() {
        nav.askWhoIsListening(.add)
        #expect(nav.showProfileOverlay)
        if case .add = nav.listenerRequest {} else { Issue.record("the request got lost") }

        nav.askWhoIsListening()
        #expect(nav.listenerRequest == nil)
    }

    // MARK: The welcome

    @Test("the welcome gives way to Settings and to songs that were found, and comes back")
    func welcome() {
        #expect(!nav.showsWelcome)
        nav.isWelcoming = true
        #expect(nav.showsWelcome)

        nav.openSettings()
        #expect(!nav.showsWelcome)
        nav.closeDetour()
        #expect(nav.showsWelcome)

        nav.showsFoundSongs = true
        #expect(!nav.showsWelcome)
        nav.showsFoundSongs = false

        nav.endWelcome()
        #expect(!nav.showsWelcome)
    }

    @Test("choosing a screen ends the welcome")
    func welcomeEndsWithAChoice() {
        nav.isWelcoming = true
        nav.sidebar = .fixed(.downloads)
        #expect(!nav.isWelcoming)
    }
}
