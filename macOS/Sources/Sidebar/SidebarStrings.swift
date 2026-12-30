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

    /// Where the rows start: under the edge of the search field above them.
    static let rowEdge: CGFloat = 12
    /// Where the system list starts its rows once one of them can open. It then keeps room
    /// for a chevron in front of every row, and rows without one take that room back.
    static let edgeWithChevrons: CGFloat = 25
    static let trailingGutter: CGFloat = 4
    /// Section names stand over the icons of their rows.
    static let headerInset: CGFloat = 8
    /// What is left of a section's line while the pointer is over it: the system then puts
    /// its fold arrow at the end.
    static let headerWidthBesideArrow: CGFloat = 184
}

extension EnvironmentValues {
    /// Where the system list starts its rows at the moment.
    @Entry var sidebarListEdge = SidebarMetrics.edgeWithChevrons
}

extension View {
    /// Keeps the buttons of a section's line where they are when the fold arrow comes up.
    /// They would make way for it, and a click meant for one would fold the section.
    func headerWithButtons() -> some View {
        frame(maxWidth: SidebarMetrics.headerWidthBesideArrow, alignment: .leading)
    }
}
