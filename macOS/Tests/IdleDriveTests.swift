import AppKit
@testable import MacAMP
import SwiftUI
import Testing

/// Night drive by itself, and the picture that steps back while somebody looks through a list.
@Suite("Idle drive and browsing")
@MainActor
struct IdleDriveTests {
    private final class Clock {
        var idle: TimeInterval = 0
        var mayStart = true
    }

    private let nav: NavigationModel
    private let clock = Clock()
    private let drive: IdleDrive

    init() throws {
        let suite = "idle-drive-tests-\(UUID().uuidString)"
        let state = try NowPlayingState(defaults: #require(UserDefaults(suiteName: suite)))
        state.mode = .cassette
        nav = NavigationModel(store: SidebarSelectionStore(profileId: 7, suiteName: suite), nowPlaying: state)
        drive = IdleDrive(nav: nav, idleTime: { [clock] in clock.idle }, mayStart: { [clock] in clock.mayStart })
    }

    @Test("a picture steps back to what the app ships with while browsing, a darker one stays")
    func picture() throws {
        let settings = try AppSettings(defaults: #require(UserDefaults(suiteName: "look-tests-\(UUID().uuidString)")))
        #expect(settings.artworkStrength(whileBrowsing: false) == 0.4)
        #expect(settings.artworkStrength(whileBrowsing: true) == 0.4)
        for (chosen, browsing) in [(0.69, 0.4), (1, 0.4), (0.2, 0.2), (0, 0)] {
            settings.artworkStrength = chosen
            #expect(settings.artworkStrength(whileBrowsing: false) == chosen)
            #expect(settings.artworkStrength(whileBrowsing: true) == browsing)
        }
    }

    @Test("it starts once nobody has touched the Mac for long enough, not before")
    func start() {
        clock.idle = IdleDrive.patience - 30
        #expect(drive.look(isWanted: true) == .seconds(30))
        #expect(!drive.isDriving)

        clock.idle = IdleDrive.patience
        _ = drive.look(isWanted: true)
        #expect(drive.isDriving)
        #expect(nav.showNowPlayingOverlay)
        #expect(nav.nowPlaying.mode == .drive)
    }

    @Test("the first movement brings back exactly what was there", arguments: [true, false])
    func end(wasPlayerOpen: Bool) {
        nav.showNowPlayingOverlay = wasPlayerOpen
        clock.idle = 500
        _ = drive.look(isWanted: true)
        #expect(drive.isDriving)

        clock.idle = 0.2
        _ = drive.look(isWanted: true)
        #expect(!drive.isDriving)
        #expect(nav.showNowPlayingOverlay == wasPlayerOpen)
        #expect(nav.nowPlaying.mode == .cassette)
    }

    @Test("it comes without the controls, and the listener's own screen has them again")
    func controls() {
        clock.idle = 500
        _ = drive.look(isWanted: true)
        nav.nowPlaying.turned()
        #expect(!nav.nowPlayingShowsControls)

        clock.idle = 0
        _ = drive.look(isWanted: true)
        nav.nowPlaying.turned()
        #expect(nav.nowPlaying.isAwake)
    }

    @Test("it stays away while something is open, and from a Night drive the listener chose")
    func staysAway() {
        clock.idle = 500
        clock.mayStart = false
        _ = drive.look(isWanted: true)
        #expect(!drive.isDriving)

        clock.mayStart = true
        nav.isSearchOpen = true
        _ = drive.look(isWanted: true)
        #expect(!drive.isDriving)

        nav.isSearchOpen = false
        nav.showNowPlayingOverlay = true
        nav.nowPlaying.mode = .drive
        _ = drive.look(isWanted: true)
        #expect(!drive.isDriving)
    }

    @Test("when the music ends it waits for the movement that ends it, then stops looking")
    func musicEnds() {
        clock.idle = 500
        _ = drive.look(isWanted: true)
        #expect(drive.look(isWanted: false) != nil)
        #expect(drive.isDriving)

        clock.idle = 0
        #expect(drive.look(isWanted: false) == nil)
        #expect(!drive.isDriving)
        #expect(drive.look(isWanted: false) == nil)
    }

    @Test("looking through a list counts for a moment after the last movement")
    func browsing() async throws {
        let watch = BrowsingWatch(patience: .milliseconds(120))
        watch.moved(in: nav)
        #expect(nav.isBrowsing)
        for _ in 0 ..< 40 where nav.isBrowsing {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!nav.isBrowsing)

        watch.moved(in: nav)
        #expect(nav.isBrowsing)
        watch.left(nav)
        #expect(!nav.isBrowsing)
    }

    @Test("the pointer is heard over a list, whose rows keep it from everything around them")
    func pointerOverAList() throws {
        let host = NSHostingView(
            rootView: List(0 ..< 40, id: \.self) { Text(verbatim: "Song \($0)") }
                .tellsWhenBrowsed(true)
                .environment(nav)
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        defer { window.close() }

        let area = try #require(Self.pointerArea(in: host))
        area.updateTrackingAreas()
        #expect(area.frame.size == host.bounds.size)
        #expect(area.trackingAreas.first?.options
            .contains([.mouseMoved, .mouseEnteredAndExited, .inVisibleRect]) == true)
        #expect(area.hitTest(NSPoint(x: 20, y: 20)) == nil)

        let event = try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: NSPoint(x: 20, y: 20), modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0
        ))
        area.mouseMoved(with: event)
        #expect(nav.isBrowsing)
        area.mouseExited(with: event)
        #expect(!nav.isBrowsing)
    }

    private static func pointerArea(in view: NSView) -> PointerAreaView? {
        view as? PointerAreaView ?? view.subviews.lazy.compactMap { pointerArea(in: $0) }.first
    }
}
