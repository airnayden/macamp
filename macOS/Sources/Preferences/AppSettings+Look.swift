// AppSettings+Look — how the window looks and what its lights do.
//
// Each value lives in the defaults alone, hence the hand-written observation calls, and is
// read so that "never chosen" gives the look the app ships with.
import Foundation

extension AppSettings {
    /// How much of the picture shows behind the lists, `0...1`.
    var artworkStrength: Double {
        get {
            access(keyPath: \.artworkStrength)
            let stored = defaults.object(forKey: AppSettingsKeys.artworkStrength) as? Double
            return min(1, max(0, stored ?? Self.shippedArtworkStrength))
        }
        set {
            withMutation(keyPath: \.artworkStrength) { defaults.set(newValue, forKey: AppSettingsKeys.artworkStrength) }
        }
    }

    /// Bright enough to be seen, and dark enough to read a list in front of it.
    static let shippedArtworkStrength = 0.4

    /// A brighter picture steps back to that while a list is being looked through.
    func artworkStrength(whileBrowsing isBrowsing: Bool) -> Double {
        isBrowsing ? min(artworkStrength, Self.shippedArtworkStrength) : artworkStrength
    }

    /// The lights take the colours of the cover, or stay in MacAMP's own.
    var usesCoverColours: Bool {
        get { stored(\.usesCoverColours, AppSettingsKeys.usesCoverColours) }
        set { store(newValue, \.usesCoverColours, AppSettingsKeys.usesCoverColours) }
    }

    /// The lights in the picture move with the sound.
    var lightsFollowMusic: Bool {
        get { stored(\.lightsFollowMusic, AppSettingsKeys.lightsFollowMusic) }
        set { store(newValue, \.lightsFollowMusic, AppSettingsKeys.lightsFollowMusic) }
    }

    /// The picture darkens while the pointer is on a list.
    var dimsWhileBrowsing: Bool {
        get { stored(\.dimsWhileBrowsing, AppSettingsKeys.dimsWhileBrowsing) }
        set { store(newValue, \.dimsWhileBrowsing, AppSettingsKeys.dimsWhileBrowsing) }
    }

    /// Night drive opens by itself once nobody has touched the Mac for a while.
    var drivesWhenIdle: Bool {
        get { stored(\.drivesWhenIdle, AppSettingsKeys.drivesWhenIdle) }
        set { store(newValue, \.drivesWhenIdle, AppSettingsKeys.drivesWhenIdle) }
    }

    var showsMenuBarPlayer: Bool {
        get { stored(\.showsMenuBarPlayer, AppSettingsKeys.showsMenuBarPlayer) }
        set { store(newValue, \.showsMenuBarPlayer, AppSettingsKeys.showsMenuBarPlayer) }
    }

    /// - Parameter shipped: what it is until somebody chooses.
    func stored(_ path: KeyPath<AppSettings, Bool>, _ key: String, shipped: Bool = true) -> Bool {
        access(keyPath: path)
        return defaults.object(forKey: key) as? Bool ?? shipped
    }

    func store(_ value: Bool, _ path: KeyPath<AppSettings, Bool>, _ key: String) {
        withMutation(keyPath: path) { defaults.set(value, forKey: key) }
    }
}
