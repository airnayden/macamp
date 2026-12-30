import Foundation

/// Copy of the full player: the deck, its panel, Night drive and the karaoke stage.
enum NowPlayingStrings {
    static let modes = LocalizedStringResource(
        "app.nowPlaying.modes",
        defaultValue: "Now playing",
        comment: "Accessibility name of the three-way switch at the top of the full player"
    )
    static let cassette = LocalizedStringResource(
        "app.nowPlaying.mode.cassette",
        defaultValue: "Cassette",
        comment: "View of the full player that shows a cassette deck. Short, it stands on a switch"
    )
    static let amplifier = LocalizedStringResource(
        "app.nowPlaying.mode.amplifier",
        defaultValue: "Amplifier",
        comment: "View of the full player that shows a tube amplifier. Short, it stands on a switch"
    )
    static let showAmplifier = LocalizedStringResource(
        "app.nowPlaying.showAmplifier",
        defaultValue: "Show amplifier",
        comment: "Button of the full player: shows the tube amplifier instead of the cassette deck"
    )
    static let drive = LocalizedStringResource(
        "app.nowPlaying.mode.drive",
        defaultValue: "Night drive",
        comment: "View of the full player that shows only the MacAMP city picture moving with the music. Short, it stands on a switch"
    )
    static let showCover = LocalizedStringResource(
        "app.nowPlaying.showCover",
        defaultValue: "Show cover",
        comment: "Button of the full player: shows the album cover instead of the cassette"
    )
    static let showCassette = LocalizedStringResource(
        "app.nowPlaying.showCassette",
        defaultValue: "Show cassette",
        comment: "Button of the full player: shows the cassette instead of the album cover"
    )

    // MARK: Time of night

    static let timeOfNight = LocalizedStringResource(
        "app.nowPlaying.timeOfNight",
        defaultValue: "Time of night",
        comment: "Menu of Night drive that picks the light in the city picture"
    )

    static func name(of time: TimeOfNight) -> LocalizedStringResource {
        switch time {
        case .dawn: LocalizedStringResource(
                "app.nowPlaying.timeOfNight.dawn",
                defaultValue: "Dawn",
                comment: "Light in the city picture: early morning"
            )
        case .sunset: LocalizedStringResource(
                "app.nowPlaying.timeOfNight.sunset",
                defaultValue: "Sunset",
                comment: "Light in the city picture: evening"
            )
        case .night: LocalizedStringResource(
                "app.nowPlaying.timeOfNight.night",
                defaultValue: "Night",
                comment: "Light in the city picture: night"
            )
        case .clock: LocalizedStringResource(
                "app.nowPlaying.timeOfNight.clock",
                defaultValue: "Follow the clock",
                comment: "Light in the city picture: dawn, sunset or night, depending on what time it is"
            )
        }
    }

    // MARK: Deck

    static let deck = LocalizedStringResource(
        "app.nowPlaying.deck",
        defaultValue: "Cassette deck",
        comment: "Accessibility name of the cassette deck in the full player"
    )
    static let cover = LocalizedStringResource(
        "app.nowPlaying.cover",
        defaultValue: "Album cover",
        comment: "Accessibility name of the large cover in the full player"
    )

    static func cassette(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.nowPlaying.cassetteNamed",
            defaultValue: "Cassette: \(name)",
            comment: "Accessibility name of the cassette in the deck. The placeholder is the playlist, album or song on its label"
        )
    }

    static let sideA = LocalizedStringResource(
        "app.nowPlaying.sideA",
        defaultValue: "Side A",
        comment: "The first side of a cassette"
    )
    static let sideB = LocalizedStringResource(
        "app.nowPlaying.sideB",
        defaultValue: "Side B",
        comment: "The second side of a cassette"
    )

    static func timeLeft(_ time: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.nowPlaying.timeLeft",
            defaultValue: "\(time) left",
            comment: "How much of this side of the cassette is still to play. The placeholder is a time such as 18:25"
        )
    }

    static let turnOver = LocalizedStringResource(
        "app.nowPlaying.turnOver",
        defaultValue: "Turn over",
        comment: "Key of the cassette deck that turns the cassette over. At most about 12 letters"
    )
    static let turnOverHelp = LocalizedStringResource(
        "app.nowPlaying.turnOverHelp",
        defaultValue: "Play the other side",
        comment: "Tooltip of the key that turns the cassette over"
    )
    static let blankTape = LocalizedStringResource(
        "app.nowPlaying.blankTape",
        defaultValue: "Blank tape",
        comment: "Under the cassette of a playlist that has no songs yet. A cassette nothing has been recorded on."
    )

    static let noTape = LocalizedStringResource(
        "app.nowPlaying.noTape",
        defaultValue: "No tape in the deck",
        comment: "Status of the cassette deck while a single song plays, or nothing"
    )
    static let chooseTape = LocalizedStringResource(
        "app.nowPlaying.chooseTape",
        defaultValue: "Choose a tape",
        comment: "Key of the cassette deck that shows the listener's playlists as cassettes"
    )
    static let leftChannel = LocalizedStringResource(
        "app.nowPlaying.leftChannel",
        defaultValue: "Left",
        comment: "Printed on the level meter of the left channel"
    )
    static let rightChannel = LocalizedStringResource(
        "app.nowPlaying.rightChannel",
        defaultValue: "Right",
        comment: "Printed on the level meter of the right channel"
    )

    // MARK: Panel

    static let tabs = LocalizedStringResource(
        "app.nowPlaying.tabs",
        defaultValue: "Show",
        comment: "Accessibility name of the switch between lyrics, up next and tapes"
    )
    static let upNext = LocalizedStringResource(
        "app.nowPlaying.upNext",
        defaultValue: "Up next",
        comment: "Tab of the full player with the songs that come next"
    )
    static let tapes = LocalizedStringResource(
        "app.nowPlaying.tapes",
        defaultValue: "Tapes",
        comment: "Tab of the full player with the listener's playlists as cassettes"
    )
    static let playFromHere = LocalizedStringResource(
        "app.nowPlaying.playFromHere",
        defaultValue: "Play from this line",
        comment: "Tooltip of a line of lyrics"
    )
    static let queued = LocalizedStringResource(
        "app.nowPlaying.queued",
        defaultValue: "Your queue",
        comment: "Heading over the songs the listener put in the queue"
    )
    static let afterThat = LocalizedStringResource(
        "app.nowPlaying.afterThat",
        defaultValue: "After that",
        comment: "Heading over the songs that play once the queue is empty"
    )
    static let nothingNext = LocalizedStringResource(
        "app.nowPlaying.nothingNext",
        defaultValue: "Nothing comes after this song",
        comment: "Shown in the Up next tab when no song follows"
    )
    static let nothingAfterQueue = LocalizedStringResource(
        "app.nowPlaying.nothingAfterQueue",
        defaultValue: "The music stops there.",
        comment: "On the Queue screen under the heading 'After that', when no song follows the queue"
    )
    static let repeatsSong = LocalizedStringResource(
        "app.nowPlaying.repeatsSong",
        defaultValue: "This song repeats until you turn repeat off.",
        comment: "Shown in the Up next tab while repeat is set to one song"
    )
    static let inTheDeck = LocalizedStringResource(
        "app.nowPlaying.inTheDeck",
        defaultValue: "In the deck",
        comment: "Beside the playlist that is playing, in the list of cassettes"
    )

    // MARK: Karaoke stage

    static let singersVoice = LocalizedStringResource(
        "app.nowPlaying.singersVoice",
        defaultValue: "Singer’s voice",
        comment: "Switch on the karaoke stage. Its lamp is lit while the singer can be heard"
    )
    static let singersVoiceHelp = LocalizedStringResource(
        "app.nowPlaying.singersVoiceHelp",
        defaultValue: "Turn the singer’s voice on or off",
        comment: "Tooltip of the switch for the singer's voice"
    )

    static func song(_ title: String, by artist: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.nowPlaying.songByArtist",
            defaultValue: "\(title) by \(artist)",
            comment: "A song and who sings it, on the karaoke stage"
        )
    }

    static func nextToSing(_ song: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.nowPlaying.nextToSing",
            defaultValue: "Next to sing: \(song)",
            comment: "At the foot of the karaoke stage. The placeholder is a song and its artist"
        )
    }

    static let noKaraokeYet = LocalizedStringResource(
        "app.nowPlaying.noKaraokeYet",
        defaultValue: "The singer is still in this song. MacAMP can take the voice out for you, here on this Mac.",
        comment: "On the karaoke stage, above the button that makes a karaoke version"
    )
    static let makingKaraoke = LocalizedStringResource(
        "app.nowPlaying.makingKaraoke",
        defaultValue: "Taking the voice out of this song",
        comment: "On the karaoke stage while the karaoke version is being made"
    )
}
