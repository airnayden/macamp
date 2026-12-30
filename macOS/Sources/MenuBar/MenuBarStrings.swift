// MenuBarStrings — the words of the little player in the menu bar.
import Foundation

enum MenuBarStrings {
    static let open = LocalizedStringResource(
        "app.menubar.open",
        defaultValue: "Open MacAMP",
        comment: "In the little player in the menu bar: brings the main window to the front. MacAMP is the app's name and stays as it is"
    )
    static let quit = LocalizedStringResource(
        "app.menubar.quit",
        defaultValue: "Quit",
        comment: "Menu-bar action that quits the app"
    )
    static let miniPlayer = LocalizedStringResource(
        "app.menubar.miniPlayer",
        defaultValue: "Mini Player",
        comment: "Accessibility label for the menu-bar mini-player popover"
    )

    static func next(_ song: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.menubar.next",
            defaultValue: "Next: \(song)",
            comment: "At the foot of the little player in the menu bar. The placeholder is the title of the song that plays next"
        )
    }
}
