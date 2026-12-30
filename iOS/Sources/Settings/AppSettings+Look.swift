// AppSettings+Look — how the app looks and what its lights do.
//
// Each value lives in the defaults alone, hence the hand-written observation calls, and is
// read so that "never chosen" gives the look the app ships with.
import DesignSystem
import Foundation
import SwiftUI

extension AppSettings {
    /// The token set the whole app renders from.
    var designTokens: DesignTokens {
        switch themePreset {
        case .macAMP:
            DesignTokens(
                colors: .macAMP,
                spacing: .standard, typography: .standard, radii: .standard, elevation: .standard, motion: .standard
            )
        case .tube: .tube
        }
    }

    /// Night or day, or `nil` to go by the iPhone. The tube look has no day.
    var colorScheme: ColorScheme? {
        themePreset == .tube ? .dark : appearance.colorScheme
    }

    /// How much of the picture shows behind the lists, `0...1`.
    var artworkStrength: Double {
        get {
            access(keyPath: \.artworkStrength)
            let stored = defaults.object(forKey: LookKeys.artworkStrength) as? Double
            return min(1, max(0, stored ?? Self.shippedArtworkStrength))
        }
        set {
            withMutation(keyPath: \.artworkStrength) { defaults.set(newValue, forKey: LookKeys.artworkStrength) }
        }
    }

    /// Bright enough to be seen, and dark enough to read a list in front of it.
    static let shippedArtworkStrength = 0.4

    /// The lights take the colours of the cover, or stay in MacAMP's own.
    var usesCoverColours: Bool {
        get { stored(\.usesCoverColours, LookKeys.usesCoverColours) }
        set { store(newValue, \.usesCoverColours, LookKeys.usesCoverColours) }
    }

    /// The lights in the picture move with the sound.
    var lightsFollowMusic: Bool {
        get { stored(\.lightsFollowMusic, LookKeys.lightsFollowMusic) }
        set { store(newValue, \.lightsFollowMusic, LookKeys.lightsFollowMusic) }
    }

    /// The light Night drive paints the city in.
    var timeOfNight: TimeOfNight {
        get {
            access(keyPath: \.timeOfNight)
            return defaults.string(forKey: LookKeys.timeOfNight).flatMap(TimeOfNight.init) ?? .night
        }
        set {
            withMutation(keyPath: \.timeOfNight) { defaults.set(newValue.rawValue, forKey: LookKeys.timeOfNight) }
        }
    }

    /// Both are on until somebody switches them off.
    private func stored(_ path: KeyPath<AppSettings, Bool>, _ key: String) -> Bool {
        access(keyPath: path)
        return defaults.object(forKey: key) as? Bool ?? true
    }

    private func store(_ value: Bool, _ path: KeyPath<AppSettings, Bool>, _ key: String) {
        withMutation(keyPath: path) { defaults.set(value, forKey: key) }
    }

    private enum LookKeys {
        static let artworkStrength = "com.example.macamp.settings.look.artworkStrength"
        static let usesCoverColours = "com.example.macamp.settings.look.coverColours"
        static let lightsFollowMusic = "com.example.macamp.settings.look.musicLights"
        static let timeOfNight = "com.example.macamp.settings.look.timeOfNight"
    }
}
