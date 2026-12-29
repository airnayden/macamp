import Foundation
import SwiftUI

/// Copy only the sidebar shows.
enum SidebarStrings {
    static let settings = LocalizedStringResource(
        "app.sidebar.settings",
        defaultValue: "Settings",
        comment: "Row at the foot of the sidebar that opens the settings window"
    )
}

enum SidebarMetrics {
    /// The strip the window's three round buttons sit in.
    static let titleBarHeight: CGFloat = 38

    /// The system list keeps room for a chevron in front of every row. Rows without one
    /// take that room back, so they line up with the search field above them.
    static let chevronGutter: CGFloat = 13
    static let trailingGutter: CGFloat = 4
    /// Section names stand over the icons of their rows.
    static let headerInset: CGFloat = 8
    /// What is left of a section's line while the pointer is over it: the system then puts
    /// its fold arrow at the end.
    static let headerWidthBesideArrow: CGFloat = 184
}

extension View {
    /// Keeps the buttons of a section's line where they are when the fold arrow comes up.
    /// They would make way for it, and a click meant for one would fold the section.
    func headerWithButtons() -> some View {
        frame(maxWidth: SidebarMetrics.headerWidthBesideArrow, alignment: .leading)
    }
}
