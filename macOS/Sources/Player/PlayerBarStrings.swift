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
    static func volumeHelp(_ percentage: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.player.volume.help",
            defaultValue: "Volume \(percentage). The mouse wheel changes it too.",
            comment: "Hover tooltip of the volume slider. The placeholder is a percentage such as 62%"
        )
    }

    static let playerMute = LocalizedStringResource(
        "app.player.mute",
        defaultValue: "Mute",
        comment: "Name and tooltip of the player-bar key that silences the music"
    )
    static let playerUnmute = LocalizedStringResource(
        "app.player.unmute",
        defaultValue: "Turn the sound back on",
        comment: "Name and tooltip of the player-bar key that silences the music, while it is silent"
    )
}
