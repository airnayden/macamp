import Foundation

/// Copy that only the player bar shows.
extension MacAMPStrings {
    static let playerSound = LocalizedStringResource(
        "app.player.sound",
        defaultValue: "Sound",
        comment: "Short name on the player-bar key that opens the equalizer. At most about 9 letters"
    )
    static let playerSoundHelp = LocalizedStringResource(
        "app.player.soundHelp",
        defaultValue: "Equalizer and balance",
        comment: "Hover tooltip of the player-bar key named Sound, saying what it opens"
    )

    /// - Parameter percent: the current volume, `0...100`.
    static func volumeHelp(percent: Int) -> LocalizedStringResource {
        let amount = (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)))
        return LocalizedStringResource(
            "app.player.volumeHelp",
            defaultValue: "Volume \(amount). Double-click to mute.",
            comment: "Hover tooltip of the volume knob. The placeholder is a percentage such as 62%"
        )
    }
}
