// SoundStrings — the words of the Sound screen that nothing else says.
import Foundation

enum SoundStrings {
    static let file = LocalizedStringResource(
        "app.sound.file",
        defaultValue: "File",
        comment: "On the Sound screen: the format of the playing file"
    )

    static let morePresets = LocalizedStringResource(
        "app.sound.morePresets",
        defaultValue: "More",
        comment: "Key that opens a menu with the other equalizer presets"
    )

    static let headphones = LocalizedStringResource(
        "app.sound.headphones",
        defaultValue: "Headphone profile…",
        comment: "Button: opens the filters made for one model of headphones"
    )

    static let headphonesTitle = LocalizedStringResource(
        "app.sound.headphones.title",
        defaultValue: "Headphone profile",
        comment: "Title of the sheet with the filters for headphones"
    )

    static let headphonesMessage = LocalizedStringResource(
        "app.sound.headphones.message",
        defaultValue: "Filters that even out one model of headphones. They work together with the ten faders.",
        comment: "Explains the headphone profile"
    )

    static let headphonesUse = LocalizedStringResource(
        "app.sound.headphones.use",
        defaultValue: "Use these filters",
        comment: "Switch: turns the headphone filters on"
    )

    static let throughDetail = LocalizedStringResource(
        "app.sound.through.detail",
        defaultValue: "Where the sound goes",
        comment: "Under “Playing through” on the Sound screen"
    )

    static let balanceDetail = LocalizedStringResource(
        "app.sound.balance.detail",
        defaultValue: "Left and right",
        comment: "Under “Balance” while it is in the middle"
    )

    static func balanceLeft(_ percent: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.sound.balance.left",
            defaultValue: "\(percent) to the left",
            comment: "Under “Balance”; %@ is a percentage"
        )
    }

    static func balanceRight(_ percent: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.sound.balance.right",
            defaultValue: "\(percent) to the right",
            comment: "Under “Balance”; %@ is a percentage"
        )
    }

    static let noGaps = LocalizedStringResource(
        "app.sound.noGaps",
        defaultValue: "No gaps",
        comment: "On the Sound screen: songs follow each other without a pause"
    )

    static let noGapsDetail = LocalizedStringResource(
        "app.sound.noGaps.detail",
        defaultValue: "Songs run together",
        comment: "Under “No gaps” on the Sound screen"
    )

    static let toLeft = LocalizedStringResource(
        "app.sound.balance.toLeft",
        defaultValue: "Left side only",
        comment: "Button beside the balance slider"
    )

    static let toRight = LocalizedStringResource(
        "app.sound.balance.toRight",
        defaultValue: "Right side only",
        comment: "Button beside the balance slider"
    )

    static let crossfeedDetail = LocalizedStringResource(
        "app.sound.crossfeed.detail",
        defaultValue: "For headphones",
        comment: "Under “Crossfeed” on the Sound screen"
    )
}
