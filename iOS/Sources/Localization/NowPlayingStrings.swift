import Foundation
import Services

/// Copy of the full player and of the screens it opens.
enum NowPlayingStrings {
    static let modes = LocalizedStringResource(
        "ios.nowPlaying.modes",
        defaultValue: "Now playing",
        comment: "Accessibility name of the three-way switch at the top of the full player"
    )
    static let close = LocalizedStringResource(
        "ios.nowPlaying.close",
        defaultValue: "Close",
        comment: "Button with an arrow down: closes the full player or a sheet"
    )
    static let more = LocalizedStringResource(
        "ios.nowPlaying.more",
        defaultValue: "More",
        comment: "Accessibility name of a menu with more actions; also the last key in the row of equalizer presets. As short as possible"
    )
    static let cassette = LocalizedStringResource(
        "ios.nowPlaying.mode.cassette",
        defaultValue: "Cassette",
        comment: "View of the full player that shows a cassette deck. Short, it stands on a switch"
    )
    static let amplifier = LocalizedStringResource(
        "ios.nowPlaying.mode.amplifier",
        defaultValue: "Amplifier",
        comment: "View of the full player that shows a tube amplifier. Short, it stands on a switch"
    )
    static let drive = LocalizedStringResource(
        "ios.nowPlaying.mode.drive",
        defaultValue: "Night drive",
        comment: "View of the full player that shows only the MacAMP city picture moving with the music. Short, it stands on a switch"
    )
    static let sound = LocalizedStringResource(
        "ios.nowPlaying.sound",
        defaultValue: "Sound",
        comment: "Name of the screen with the equalizer, and of the part of Settings about it"
    )
    static let evenLoudness = LocalizedStringResource(
        "ios.nowPlaying.evenLoudness",
        defaultValue: "Even loudness",
        comment: "Setting that makes loud and quiet songs play equally loud (ReplayGain)"
    )
    static let openAlbum = LocalizedStringResource(
        "ios.nowPlaying.openAlbum",
        defaultValue: "Shows this album in the library",
        comment: "VoiceOver hint of the album name in the full player"
    )
    static let timeOfNight = LocalizedStringResource(
        "ios.nowPlaying.timeOfNight",
        defaultValue: "Time of night",
        comment: "Menu that picks the light in the city picture"
    )
    static let cover = LocalizedStringResource(
        "ios.nowPlaying.cover",
        defaultValue: "Album cover",
        comment: "Accessibility name of the cover on the amplifier"
    )
    static let sideA = LocalizedStringResource(
        "ios.nowPlaying.sideA",
        defaultValue: "Side A",
        comment: "The first side of a cassette"
    )
    static let sideB = LocalizedStringResource(
        "ios.nowPlaying.sideB",
        defaultValue: "Side B",
        comment: "The second side of a cassette"
    )
    static let turnOver = LocalizedStringResource(
        "ios.nowPlaying.turnOver",
        defaultValue: "Turn over",
        comment: "Key of the cassette deck that turns the cassette over. At most about 12 letters"
    )
    static let noTape = LocalizedStringResource(
        "ios.nowPlaying.noTape",
        defaultValue: "No tape in the deck",
        comment: "Status of the cassette deck while a single song plays, or nothing"
    )
    static let leftChannel = LocalizedStringResource(
        "ios.nowPlaying.leftChannel",
        defaultValue: "Left",
        comment: "Printed on the level meter of the left channel"
    )
    static let rightChannel = LocalizedStringResource(
        "ios.nowPlaying.rightChannel",
        defaultValue: "Right",
        comment: "Printed on the level meter of the right channel"
    )
    static let playFromHere = LocalizedStringResource(
        "ios.nowPlaying.playFromHere",
        defaultValue: "Play from this line",
        comment: "VoiceOver hint of a line of lyrics"
    )
    static let upNext = LocalizedStringResource(
        "ios.nowPlaying.upNext",
        defaultValue: "Up next",
        comment: "Screen with the songs that come next"
    )
    static let queued = LocalizedStringResource(
        "ios.nowPlaying.queued",
        defaultValue: "Your queue",
        comment: "Heading over the songs the listener put in the queue"
    )
    static let clearQueue = LocalizedStringResource(
        "ios.nowPlaying.clearQueue",
        defaultValue: "Clear queue",
        comment: "Button that takes all songs out of the queue"
    )
    static let removeFromQueue = LocalizedStringResource(
        "ios.nowPlaying.removeFromQueue",
        defaultValue: "Remove from queue",
        comment: "Action on a song in the queue"
    )
    static let afterThat = LocalizedStringResource(
        "ios.nowPlaying.afterThat",
        defaultValue: "After that",
        comment: "Heading over the songs that play once the queue is empty"
    )
    static let nothingNext = LocalizedStringResource(
        "ios.nowPlaying.nothingNext",
        defaultValue: "Nothing comes after this song",
        comment: "Shown when no song follows"
    )
    static let queueHint = LocalizedStringResource(
        "ios.nowPlaying.queueHint",
        defaultValue: "Touch and hold a song in your library to add it to the queue.",
        comment: "Under the words that nothing comes after this song"
    )
    static let repeatsSong = LocalizedStringResource(
        "ios.nowPlaying.repeatsSong",
        defaultValue: "This song repeats until you turn repeat off.",
        comment: "Shown on the Up next screen while repeat is set to one song"
    )

    static func cassette(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "ios.nowPlaying.cassetteNamed",
            defaultValue: "Cassette: \(name)",
            comment: "Accessibility name of the cassette in the deck. The placeholder is the playlist, album or song on its label"
        )
    }

    static func timeLeft(_ time: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "ios.nowPlaying.timeLeft",
            defaultValue: "\(time) left",
            comment: "How much of this side of the cassette is still to play. The placeholder is a time such as 18:25"
        )
    }

    static func name(of time: TimeOfNight) -> LocalizedStringResource {
        switch time {
        case .dawn: LocalizedStringResource(
                "ios.nowPlaying.timeOfNight.dawn",
                defaultValue: "Dawn",
                comment: "Light in the city picture: early morning"
            )
        case .sunset: LocalizedStringResource(
                "ios.nowPlaying.timeOfNight.sunset",
                defaultValue: "Sunset",
                comment: "Light in the city picture: evening"
            )
        case .night: LocalizedStringResource(
                "ios.nowPlaying.timeOfNight.night",
                defaultValue: "Night",
                comment: "Light in the city picture: night"
            )
        case .clock: LocalizedStringResource(
                "ios.nowPlaying.timeOfNight.clock",
                defaultValue: "Follow the clock",
                comment: "Light in the city picture: dawn, sunset or night, depending on what time it is"
            )
        }
    }

    static func name(of mode: RepeatMode) -> LocalizedStringResource {
        switch mode {
        case .off: LocalizedStringResource(
                "ios.nowPlaying.repeat.off",
                defaultValue: "Off",
                comment: "State of the repeat button"
            )
        case .all: LocalizedStringResource(
                "ios.nowPlaying.repeat.all",
                defaultValue: "All songs",
                comment: "State of the repeat button: the whole list repeats"
            )
        case .one: LocalizedStringResource(
                "ios.nowPlaying.repeat.one",
                defaultValue: "This song",
                comment: "State of the repeat button: one song repeats"
            )
        }
    }
}
