// NowPlayingState — how the listener has set up the full player.
//
// Which of its four faces is up, whether the deck shows the tape or the cover, what the
// side panel shows and which time of night it is: chosen once and kept, also over a
// restart. Whether the controls are awake is only for the moment.
import Foundation
import Observation

enum NowPlayingMode: String, CaseIterable {
    case cassette, drive, karaoke, visualizer
}

enum NowPlayingTab: String, CaseIterable {
    case lyrics, upNext, tapes
}

/// The light in the MacAMP picture.
enum NightScene: String, CaseIterable {
    case dawn, sunset, night
}

/// What the listener picked for it: one of the three, or whatever the clock says.
enum TimeOfNight: String, CaseIterable {
    case dawn, sunset, night, clock

    /// - Parameter hour: `0...23`, only looked at when following the clock.
    func scene(hour: Int) -> NightScene {
        switch self {
        case .dawn: .dawn
        case .sunset: .sunset
        case .night: .night
        case .clock:
            switch hour {
            case 5 ..< 9: .dawn
            case 17 ..< 21: .sunset
            default: .night
            }
        }
    }
}

@MainActor
@Observable
final class NowPlayingState {
    var mode: NowPlayingMode {
        didSet { if !isLent { defaults.set(mode.rawValue, forKey: Key.mode) } }
    }

    /// The cover in the deck's window instead of the cassette.
    var showsCover: Bool {
        didSet { defaults.set(showsCover, forKey: Key.cover) }
    }

    /// The cassette deck in place of the tube look's amplifier.
    var showsDeck: Bool {
        didSet { defaults.set(showsDeck, forKey: Key.deck) }
    }

    var tab: NowPlayingTab {
        didSet { defaults.set(tab.rawValue, forKey: Key.tab) }
    }

    var timeOfNight: TimeOfNight {
        didSet { defaults.set(timeOfNight.rawValue, forKey: Key.time) }
    }

    /// Night drive puts its controls away while nobody touches the pointer.
    private(set) var isAwake = true

    /// The window fills the display, and then the visualizer puts its controls away too.
    var fillsDisplay = false

    /// The face is only up for now (see `IdleDrive`), so it is not the listener's choice.
    @ObservationIgnored private var isLent = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let patience: Duration
    @ObservationIgnored private var lastStir = ContinuousClock.now
    @ObservationIgnored private var watch: Task<Void, Never>?
    /// Something on screen that must not slide away under the pointer, such as an open
    /// menu. Asked when the controls are about to go.
    @ObservationIgnored var isBusy: @MainActor () -> Bool = { false }

    private enum Key {
        static let mode = "com.example.macamp.nowPlaying.mode"
        static let cover = "com.example.macamp.nowPlaying.showsCover"
        static let deck = "com.example.macamp.nowPlaying.showsDeck"
        static let tab = "com.example.macamp.nowPlaying.tab"
        static let time = "com.example.macamp.nowPlaying.timeOfNight"
    }

    /// - Parameter patience: how long the controls wait for the pointer to move again.
    init(defaults: UserDefaults = NowPlayingState.store, patience: Duration = .seconds(3.5)) {
        self.defaults = defaults
        self.patience = patience
        mode = Self.stored(Key.mode, in: defaults) ?? .cassette
        showsCover = defaults.bool(forKey: Key.cover)
        showsDeck = defaults.bool(forKey: Key.deck)
        tab = Self.stored(Key.tab, in: defaults) ?? .lyrics
        timeOfNight = Self.stored(Key.time, in: defaults) ?? .night
    }

    deinit {
        watch?.cancel()
    }

    /// Shows another face without making it the one that is kept.
    func lend(_ other: NowPlayingMode) {
        isLent = true
        mode = other
    }

    /// Back to the listener's own, after ``lend(_:)``.
    func takeBack(_ own: NowPlayingMode) {
        mode = own
        isLent = false
    }

    /// The pointer moved, or something else says that somebody is there.
    func stir() {
        lastStir = .now
        if !isAwake { isAwake = true }
        guard watch == nil else { return }
        watch = Task { [weak self] in
            while !Task.isCancelled {
                guard let wait = self?.timeLeft else { return }
                try? await Task.sleep(for: wait)
                guard !Task.isCancelled, let self, settle() else { continue }
                return
            }
        }
    }

    /// The screen came up or shows another face. The one that is only up for now comes
    /// without the controls: nobody is there to use them.
    func turned() {
        if !isLent { stir() }
    }

    /// Puts the controls away at once, when the pointer has left the window.
    func doze() {
        guard !isBusy() else { return stir() }
        watch?.cancel()
        watch = nil
        if isAwake { isAwake = false }
    }

    private var timeLeft: Duration {
        max(.milliseconds(50), patience - (.now - lastStir))
    }

    /// `true` once the controls are away and nobody needs to look again.
    private func settle() -> Bool {
        guard .now - lastStir >= patience else { return false }
        guard !isBusy() else {
            lastStir = .now
            return false
        }
        watch = nil
        isAwake = false
        return true
    }

    private static func stored<Value: RawRepresentable<String>>(_ key: String, in defaults: UserDefaults) -> Value? {
        guard let raw = defaults.string(forKey: key) else { return nil }
        return Value(rawValue: raw)
    }

    nonisolated static var store: UserDefaults {
        #if DEBUG
            if let suite = SidebarSelectionStore.uiTestDefaults() { return suite }
        #endif
        return .standard
    }
}
