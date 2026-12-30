// WelcomeStrings — the words on the welcome screen.
import Foundation

enum WelcomeStrings {
    static let title = LocalizedStringResource(
        "app.welcome.title",
        defaultValue: "Where is your music?",
        comment: "Heading of the welcome screen, shown while the library is empty"
    )
    static let message = LocalizedStringResource(
        "app.welcome.message",
        defaultValue: "Choose a folder and MacAMP adds every song in it. Your files stay where they are, and new ones show up by themselves.",
        comment: "Below the heading of the welcome screen"
    )
    static let chooseFolder = LocalizedStringResource(
        "app.welcome.chooseFolder",
        defaultValue: "Choose a folder",
        comment: "Main button of the welcome screen. Opens the system's folder picker"
    )
    static let download = LocalizedStringResource(
        "app.welcome.download",
        defaultValue: "Download from a link",
        comment: "Second button of the welcome screen. Opens the Downloads screen with the cursor in the field for links"
    )
    static let promise = LocalizedStringResource(
        "app.welcome.promise",
        defaultValue: "No account and no ads.",
        comment: "Small print on the welcome screen"
    )
    static let playerHint = LocalizedStringResource(
        "app.welcome.playerHint",
        defaultValue: "Add music to switch it on",
        comment: "In the player bar below \"Not Playing\" while the library is empty. \"It\" is the player, made to look like a hi-fi"
    )
}
