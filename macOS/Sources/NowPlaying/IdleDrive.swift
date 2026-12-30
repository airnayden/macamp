// IdleDrive — Night drive by itself: music is playing and nobody has touched the Mac for two
// minutes. The first movement brings back exactly what was there before.
import AppKit
import CoreGraphics
import SwiftUI

@MainActor
final class IdleDrive {
    /// How long nobody touches anything before it starts.
    static let patience: TimeInterval = 120

    private struct Before {
        let wasPlayerOpen: Bool
        let mode: NowPlayingMode
    }

    private let nav: NavigationModel
    private let idleTime: @MainActor () -> TimeInterval
    private let mayStart: @MainActor () -> Bool
    private var before: Before?

    /// - Parameters:
    ///   - idleTime: seconds since the last movement, click or key.
    ///   - mayStart: whether nothing is open that must stay where it is.
    init(
        nav: NavigationModel,
        idleTime: @escaping @MainActor () -> TimeInterval = IdleDrive.secondsUntouched,
        mayStart: @escaping @MainActor () -> Bool = IdleDrive.nothingIsOpen
    ) {
        self.nav = nav
        self.idleTime = idleTime
        self.mayStart = mayStart
    }

    var isDriving: Bool {
        before != nil
    }

    /// Looks once, and says how long to wait before looking again. `nil` when there is
    /// nothing more to look for.
    func look(isWanted: Bool) -> Duration? {
        let idle = idleTime()
        if isDriving {
            guard idle < 1 else { return .milliseconds(300) }
            end()
        }
        guard isWanted else { return nil }
        if idle >= Self.patience, mayStart(), !nav.isSearchOpen, !nav.showProfileOverlay, !isInDrive {
            start()
            return .milliseconds(300)
        }
        return .seconds(max(2, Self.patience - idle))
    }

    private var isInDrive: Bool {
        nav.showNowPlayingOverlay && nav.nowPlaying.mode == .drive
    }

    private func start() {
        before = Before(wasPlayerOpen: nav.showNowPlayingOverlay, mode: nav.nowPlaying.mode)
        withAnimation(.easeInOut(duration: 0.8)) {
            nav.nowPlaying.lend(.drive)
            nav.showNowPlayingOverlay = true
        }
        nav.nowPlaying.doze()
    }

    private func end() {
        guard let before else { return }
        self.before = nil
        withAnimation(.easeInOut(duration: 0.4)) {
            nav.showNowPlayingOverlay = before.wasPlayerOpen
            nav.nowPlaying.takeBack(before.mode)
        }
        nav.nowPlaying.stir()
    }

    static func secondsUntouched() -> TimeInterval {
        // Every kind of input at once has no name of its own in the headers.
        guard let anything = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anything)
    }

    /// Only the app in front, and never over a sheet, a menu or a popover, or while VoiceOver
    /// reads what is there.
    static func nothingIsOpen() -> Bool {
        NSApp.isActive && !NowPlayingScreen.somethingIsOpen
    }
}

/// Watches while music plays, if Settings say so.
struct IdleDriveWatch: ViewModifier {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav

    @State private var drive: IdleDrive?

    func body(content: Content) -> some View {
        let isWanted = settings.drivesWhenIdle && environment.player.isPlaying
        content.task(id: isWanted) {
            let drive = drive ?? IdleDrive(nav: nav)
            self.drive = drive
            while !Task.isCancelled, let wait = drive.look(isWanted: isWanted) {
                try? await Task.sleep(for: wait)
            }
        }
    }
}
